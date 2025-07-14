%%----------------------------------------------------
%% 远航悬赏
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(shipping).

%% API
-export([
    init/0
    ,login/1
    ,flush/1
    ,fire/1
    ,info/1
    ,order_timeout/2
    ,do_order/3
    ,finish_order/3
    ,one_finish_order/1
    ,refresh_orders/1
    ,is_open_holiday/1
]).
-export([
    gm_reward/1
    ,gm_test_refresh/3
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("timer.hrl").
-include("shipping.hrl").
-include("package.hrl").
-include("say.hrl").
-include("log.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("privilege.hrl").
-include("holiday.hrl").

%%%===================================================================
%%% API
%%%===================================================================
gm_reward(Role = #role{m_shipping = #m_shipping{do_list = DoList}}) ->
    OrderIdList = [OrderId || #shipping_order{order_id = OrderId} <- DoList],
    set_reward(OrderIdList, Role).

set_reward([], Role) ->
    Role;
set_reward([OrderId | Rest], Role) ->
    NewRole = do_set_reward(Role, OrderId),
    set_reward(Rest, NewRole).

do_set_reward(Role = #role{m_shipping = MShipping = #m_shipping{do_list = Orders}}, OrderId) ->
    case lists:keyfind(OrderId, #shipping_order.order_id, Orders) of
        Order = #shipping_order{status = ?shipping_order_status_doing} ->
            NewOrder = Order#shipping_order{status = ?shipping_order_status_reward},
            NewOrders = lists:keyreplace(OrderId, #shipping_order.order_id, Orders, NewOrder),
            NewMShipping = MShipping#m_shipping{do_list = NewOrders},
            NRole = Role#role{m_shipping = NewMShipping},
            push_order_ref(NRole, NewOrder),
            NRole;
        _ ->
            Role
    end.

%% @doc 初始化
-spec init() -> #m_shipping{}.
init() -> #m_shipping{}.

%% @doc 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    set_timer(Role).

%% @doc 5点更新
-spec flush(#role{}) -> {ok, #role{}}.
flush(Role = #role{lev = Lev, m_shipping = MShipping}) ->
    case Lev >= shipping_data:get_const(guild_lev) of
        true ->
            NewMShipping = MShipping#m_shipping{day_times = 0, free_times = 0, coin_times = 0, rand_counts = []},
            NRole = Role#role{m_shipping = NewMShipping},
            push_shipping_info(NRole),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% @doc 升级触发
-spec fire(#role{}) -> {ok, #role{}}.
fire(Role = #role{lev = Lev, m_shipping = MShipping = #m_shipping{rand_counts = RandCounts, apear_list = ApearList, all_times = AllTime, next_order_id = NextId}}) ->
    case Lev >= shipping_data:get_const(guild_lev) andalso AllTime == 0 andalso NextId == 1 of
        true ->
            {NewOrders, NewNextId, RandIds} = do_refresh_orders(Role#role{m_shipping = MShipping}, ?true),
            NewApearList = do_add_apear_count(RandIds, ApearList),
            NewRandCounts = do_add_rand_counts(RandIds, RandCounts),
            ?DEBUG("远航随机id:~w", [RandIds]),
            NRole = Role#role{m_shipping = MShipping#m_shipping{rand_counts = NewRandCounts, apear_list = NewApearList, free_list = NewOrders, next_order_id = NewNextId, all_times = AllTime + 1}},
            push_shipping_info(NRole),
            NRole;
        _ ->
            Role
    end.

%% @doc 升级触发
-spec info(#role{}) -> ok.
info(Role = #role{lev = Lev}) ->
    LimitLev = shipping_data:get_const(guild_lev),
    case Lev >= LimitLev of
        true ->
            push_shipping_info(Role);
        _ ->
            notice:alert(util:fbin(?T("~w级开启该功能"), [LimitLev])),
            ok
    end.

%% @doc 订单定时器结束 处理订单完成
-spec order_timeout(#role{}, pos_integer()) -> {ok, #role{}}.
order_timeout(Role = #role{m_shipping = MShipping = #m_shipping{do_list = Orders}}, OrderId) ->
    Now = date:unixtime(),
    case lists:keyfind(OrderId, #shipping_order.order_id, Orders) of
        Order = #shipping_order{end_time = EndTime, status = ?shipping_order_status_doing} when Now >= EndTime ->
            NewOrder = Order#shipping_order{status = ?shipping_order_status_reward},
            NewOrders = lists:keyreplace(OrderId, #shipping_order.order_id, Orders, NewOrder),
            NewMShipping = MShipping#m_shipping{do_list = NewOrders},
            NRole = Role#role{m_shipping = NewMShipping},
            push_order_ref(NRole, NewOrder),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% @doc 接取订单任务
-spec do_order(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
do_order(Role = #role{m_shipping = MShipping = #m_shipping{free_list = List, do_list = DoList}}, OrderId, PartnerIds) ->
    case checkout_arge(Role, OrderId, PartnerIds) of
        {false, Msg} ->
            {false, Msg};
        {ok, Pnts, Order = #shipping_order{order_bid = OrderBid}} ->
            Conditions = lists:flatten([shipping_data:get_condition_info(ConditionId)||ConditionId <- shipping_data:get_order_condition(OrderBid)]),
            case check_gain_cond(Conditions, Pnts) of
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    Expend = shipping_data:get_order_expend(OrderBid),
                    NewExped = case is_open_holiday(Role) of
                                   ?true ->
                                       Discount = shipping_data:get_const(discount),
                                       [{I, util:round(N * Discount / 1000)} ||{I, N} <- Expend];
                                   _ ->
                                       Expend
                               end,
                    Quality = shipping_data:get_order_quality(OrderBid),
                    Loss = format:val_to_loss(NewExped, shipping_do_order),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            Now = date:unixtime(),
                            log:log_gain(Loss, Role, NRole, ?log_shipping_do, util:fbin(?T("远航接订单,时间:~w,订单:~w, 奖励:~w"), [Now, OrderBid, shipping_data:get_order_award(OrderBid)])),
                            NewList = lists:keydelete(OrderId, #shipping_order.order_id, List),
                            NeedTime = shipping_data:get_order_need_time(OrderBid),
                            NewOrder = Order#shipping_order{end_time = Now + NeedTime, assign_ids = PartnerIds, status = ?shipping_order_status_doing},
                            NewDoList = [NewOrder | DoList],
                            NRole1 = NRole#role{m_shipping = MShipping#m_shipping{free_list = NewList, do_list = NewDoList}},
                            NRole2 = var:add_var(NRole1, day, ?var_day_hd_7003_rank_shipping, 1),
                            NewRole = role_trigger:fire(#evt_shipping{quality = Quality}, NRole2),
                            push_order_ref(NewRole, NewOrder),
                            NewRole2 = set_timer(NewRole, NewOrder, Now),

                            NewRole3 = do_shipping_monitoring(NewRole2, OrderBid),

                            {ok, NewRole3};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end
            end
    end.

do_shipping_monitoring(Role, OrderBid) ->
    List = [3, 10403, 14001, 10452, 10453, 10454],
    Award = shipping_data:get_order_award(OrderBid),
    case [Bid || {Bid, _} <- Award, lists:member(Bid, List)] of
        [_ | _] ->
            Val = var:get_var(Role, other, ?var_other_shipping_monitoring, 0),
            var:set_var(Role, other, ?var_other_shipping_monitoring, Val + 1);
        _ ->
            var:set_var(Role, other, ?var_other_shipping_monitoring, 0)
    end.

%% @doc 完成订单
-spec finish_order(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
finish_order(Role = #role{m_shipping = #m_shipping{do_list = DoList}}, OrderId, Type) ->
    case lists:keyfind(OrderId, #shipping_order.order_id, DoList) of
        #shipping_order{order_bid = Bid, status = ?shipping_order_status_doing, end_time = EndTime} when Type == ?true ->
            Now = date:unixtime(),
            ExpendTime = max(0, EndTime - Now),
            Expend = shipping_data:get_expend_by_time(ExpendTime),
            Loss = format:val_to_loss([{?assets_gold, Expend}], shipping_do_finish_order),
            do_finish_order(Role, Bid, OrderId, Loss, ?log_shipping_q_finish);
        #shipping_order{order_bid = Bid, status = ?shipping_order_status_reward} ->
            do_finish_order(Role, Bid, OrderId, [], ?log_shipping_finish);
        _ ->
            {false, ?T("订单奖励不可领取")}
    end.

do_finish_order(Role = #role{m_shipping = MShipping = #m_shipping{do_list = DoList}}, Bid, OrderId, Loss, LS) ->
    Now = date:unixtime(),
    Award = shipping_data:get_order_award(Bid),
    Gain = format:val_to_gain(Award, shipping_do_finish_order),
    case role_gain:do(Role, Loss) of
        {ok, Role1} ->
            log:log_gain(Loss, Role, Role1, LS, util:fbin(?LS("远航完成订单,时间:~w,订单:~w"), [Now, Bid])),
            case role_gain:do_notice(Role1, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role1, NRole, LS, util:fbin(?LS("远航完成订单,时间:~w,订单:~w"), [Now, Bid])),
                    NewRole = NRole#role{m_shipping = MShipping#m_shipping{do_list = lists:keydelete(OrderId, #shipping_order.order_id, DoList)}},
                    NewRole2 = del_timer(NewRole, OrderId),
                    {ok, NewRole2};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, #loss{msg = Msg}} ->
            {false, Msg}
    end.

%% @doc 一键领取
-spec one_finish_order(#role{}) -> {ok, #role{}, list()} | {false, binary()}.
one_finish_order(Role = #role{m_shipping = MShipping = #m_shipping{do_list = DoList}}) ->
    Now = date:unixtime(),
    RewardOrderList = [{OrderId, Bid} || #shipping_order{order_id = OrderId, order_bid = Bid, status = Status} <- DoList, Status =:= ?shipping_order_status_reward],
    case RewardOrderList of
        [_ | _] ->
            OrderIdList = [OrderId1 || {OrderId1, _} <- RewardOrderList],
            BidList = [Bid1 || {_, Bid1} <- RewardOrderList],
            AwardList = get_award(RewardOrderList, []),
            Gain = format:val_to_gain(AwardList, shipping_do_finish_order),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?log_shipping_finish, util:fbin(?LS("远航完成订单一键领取,时间:~w,订单:~w"), [Now, BidList])),
                    NewDoList = del_order_ids(OrderIdList, DoList),
                    NewRole = NRole#role{m_shipping = MShipping#m_shipping{do_list = NewDoList}},
                    {ok, NewRole, OrderIdList};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("目前没有可以领取的奖励")}
    end.

del_order_ids([], DoList) ->
    DoList;
del_order_ids([OrderId | Rest], DoList) ->
    NewDoList = lists:keydelete(OrderId, #shipping_order.order_id, DoList),
    del_order_ids(Rest, NewDoList).

get_award([], Acc) ->
    Acc;
get_award([{_, Bid} | Rest], Acc) ->
    case shipping_data:get_order_award(Bid) of
        Award = [_ | _] ->
            get_award(Rest, Acc ++ Award);
        _ ->
            get_award(Rest, Acc)
    end.

%% @doc 刷新订单
-spec refresh_orders(#role{}) -> {ok, list()}.
refresh_orders(Role = #role{m_shipping = MShipping = #m_shipping{rand_counts = RandCounts, apear_list = ApearList, all_times = AllTime, free_times = DayFreeCount, day_times = DayCount, coin_times = DayCoinCount}}) ->
    case check_refresh_orders(Role) of
        {?true, _Expend, _ItemExpend} ->
            {NewOrders, NewNextId, RandIds} = do_refresh_orders(Role, ?true),
            NewApearList = do_add_apear_count(RandIds, ApearList),
            NewRandCounts = do_add_rand_counts(RandIds, RandCounts),
            NewMShipping = MShipping#m_shipping{rand_counts = NewRandCounts, free_list = NewOrders, apear_list = NewApearList, next_order_id = NewNextId, all_times = AllTime+1, day_times = DayCount+1, free_times = DayFreeCount+1},
            Role1 = Role#role{m_shipping = NewMShipping},
            NewRole = role_trigger:fire(#evt_shipping_refresh{}, Role1),
            push_shipping_info(NewRole),
            {ok, NewRole};
        {_, Loss, LossItems} ->
            case role_gain:do(Role, LossItems) of
                {ok, NRole} ->
                    {NewOrders, NewNextId, RandIds} = do_refresh_orders(NRole, ?false),
                    log:log_gain(Loss, Role, NRole, ?log_shipping_ref, util:fbin(?T("远航刷新今日总次数:~w, 免费次数:~w, 刷新的订单bid:~w"), [DayCount, DayFreeCount, [BidTemp ||#shipping_order{order_bid = BidTemp} <- NewOrders]])),
                    NewApearList = do_add_apear_count(RandIds, ApearList),
                    NewRandCounts = do_add_rand_counts(RandIds, RandCounts),
                    NewMShipping = MShipping#m_shipping{rand_counts = NewRandCounts, free_list = NewOrders, apear_list = NewApearList, next_order_id = NewNextId, all_times = AllTime+1, day_times = DayCount+1, coin_times = DayCoinCount+1},
                    NRole1 = NRole#role{m_shipping = NewMShipping},
                    NewRole = role_trigger:fire(#evt_shipping_refresh{}, NRole1),
                    push_shipping_info(NewRole),
                    RefreshBids = [OrderBidT || #shipping_order{order_bid = OrderBidT} <- NewOrders],
                    log:log_gain(LossItems, Role, NRole, ?log_shipping_ref, util:fbin(?T("远航刷新今日总次数:~w, 免费次数:~w，刷新的bid:~w"), [DayCount, DayFreeCount, RefreshBids])),
                    {ok, NewRole};
                _ ->
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            {NewOrders, NewNextId, RandIds} = do_refresh_orders(NRole, ?false),
                            log:log_gain(Loss, Role, NRole, ?log_shipping_ref, util:fbin(?T("远航刷新今日总次数:~w, 免费次数:~w, 刷新的订单bid:~w"), [DayCount, DayFreeCount, [BidTemp ||#shipping_order{order_bid = BidTemp} <- NewOrders]])),
                            NewApearList = do_add_apear_count(RandIds, ApearList),
                            NewRandCounts = do_add_rand_counts(RandIds, RandCounts),
                            NewMShipping = MShipping#m_shipping{rand_counts = NewRandCounts, free_list = NewOrders, apear_list = NewApearList, next_order_id = NewNextId, all_times = AllTime+1, day_times = DayCount+1, coin_times = DayCoinCount+1},
                            NRole1 = NRole#role{m_shipping = NewMShipping},
                            NewRole = role_trigger:fire(#evt_shipping_refresh{}, NRole1),
                            push_shipping_info(NewRole),
                            RefreshBids = [OrderBidT || #shipping_order{order_bid = OrderBidT} <- NewOrders],
                            log:log_gain(Loss, Role, NRole, ?log_shipping_ref, util:fbin(?T("远航刷新今日总次数:~w, 免费次数:~w，刷新的bid:~w"), [DayCount, DayFreeCount, RefreshBids])),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end
            end;
        {false, Msg} ->
            {false, Msg}
    end.
check_refresh_orders(#role{lev = Lev, m_vip = #m_vip{lev = VipLev}, m_shipping = #m_shipping{free_times = DayFreeCount, coin_times = DayCoinCount}}) ->
    {AllCount, Expend, FreeCount} = shipping_data:get_ref_info(VipLev),
    IsFree = util:if_true(DayFreeCount >= FreeCount, ?false, ?true),
    ItemExpend = shipping_data:get_const(refresh_cost),
    LimitLev = shipping_data:get_const(guild_lev),
    case Lev >= LimitLev of
        true ->
            case DayCoinCount >= AllCount andalso IsFree == ?false of
                true ->
                    {false, ?T("刷新次数已用完")};
                _ ->
                    Loss = format:val_to_loss(Expend, shipping_refresh_orders),
                    LossItems = format:val_to_loss(ItemExpend, shipping_refresh_orders),
                    {IsFree, Loss, LossItems}
            end;
        _ ->
            {false, util:fbin(?T("~w级开启该功能"), [LimitLev])}
    end.

% 处理抽中后M次必不出数据
do_add_apear_count(RandIds, ApearList) ->
    NApearList = [{RandId, Count+1} || {RandId, Count}<- ApearList],
    do_add_apear_count2(RandIds, NApearList).
do_add_apear_count2([], ApearList) -> ApearList;
do_add_apear_count2([RandId | RandIds], ApearList) ->
    case shipping_data:get_must_no_count(RandId) of
        T when T > 0 ->
            do_add_apear_count2(RandIds, lists:keystore(RandId, 1, ApearList, {RandId, 0}));
        _ ->
           do_add_apear_count2(RandIds, ApearList)
    end.

% 处理远航概率衰减
do_add_rand_counts([], RandCounts) -> RandCounts;
do_add_rand_counts([RandId | RandIds], RandCounts) ->
    Count = list_util:keyfind(RandId, RandCounts, 0),
    NRandCounts = lists:keystore(RandId, 1, RandCounts, {RandId, Count+1}),
    do_add_rand_counts(RandIds, NRandCounts).

do_refresh_orders(Role = #role{m_shipping = #m_shipping{rand_counts = RandCounts, apear_list = ApearList, day_times = DayTimes, coin_times = CoinTimes, all_times = AllTime, next_order_id = NextId}}, IsFree) ->
    Num = shipping_data:get_const(max_quest),
    {RandListT, MustIds} =
    case AllTime == 0 of
        true ->
            {shipping_data:rand_list3(), []};
        _ ->
            HasPrivilege1 = privilege:is_effect(Role, ?privilege_shipping_purple),
            HasPrivilege2 = privilege:is_effect(Role, ?privilege_shipping_orange),
            case shipping_data:get_const(refresh_bless) of
                MustNum when MustNum>0 ->
                    case  (DayTimes + 1) rem MustNum == 0 of
                        true ->
                            {shipping_data:rand_list2(), []};
                        _ ->
                            {shipping_data:rand_list(), []}
                    end;
                _ when IsFree == ?true ->
                    {shipping_data:rand_list(), []};
                _ when CoinTimes == 0 andalso HasPrivilege1 ->
                    {shipping_data:rand_list(), shipping_data:get_const(refresh_vip)};
                _ when CoinTimes == 2 andalso HasPrivilege2 ->
                    {shipping_data:rand_list(), shipping_data:get_const(refresh_highvip)};
                _ ->
                    {shipping_data:rand_list(), []}
            end
    end,

    RandListT2 = [{RandId, Pro, LimitNum} ||{RandId, Pro, LimitNum, MustNoCount} <- RandListT,
        MustNoCount == 0 orelse (list_util:keyfind(RandId, ApearList, 999) >= MustNoCount)],

    Fun2 = fun({RandId, _Pro, LimitNum}, Acc) ->
        case shipping_data:get_pro_damping(RandId) of
            [] ->
                Acc;
            L ->
                case list_util:keyfind(RandId, RandCounts, 0) of
                    0 -> Acc;
                    Count ->
                        CountPro = list_util:keyfind(Count, L, 0),
                        lists:keyreplace(RandId, 1, Acc, {RandId, CountPro, LimitNum})
                end
        end
    end,
    RandList = lists:foldl(Fun2, RandListT2, RandListT2),

    {MustOrders, NewNextId} =
    case AllTime == 0 of
        true ->
            MustShippingIds = shipping_data:get_const(first_refresh),
            Fun = fun(OrderId, {Acc1, Acc2}) ->
                Order = to_order_info(Acc2, OrderId),
                {[Order | Acc1], Acc2 + 1}
            end,
            lists:foldl(Fun, {[], NextId}, MustShippingIds);
        _ ->
            {[], NextId}
    end,
    do_refresh_orders(Num - length(MustOrders), NewNextId, RandList, [], MustIds, MustOrders).

do_refresh_orders(0, NextId, _RandList, L, _MustIds, MustOrders) ->
    {do_refresh_orders2(L, MustOrders), NextId, [RandId||{_, RandId} <- L]};
do_refresh_orders(Num, NextId, RandList, L, [], MustOrders) ->
    Fun = fun({RandId, Pro, LimitNum}, Acc) ->
        RandNum = length([RandIdT || {_, RandIdT} <- L, RandIdT == RandId]),
        case RandNum >= LimitNum andalso LimitNum =/= 0 of
            true ->
                Acc;
            _ ->
                [{RandId, Pro, LimitNum} | Acc]
        end
    end,
    NRandList = lists:foldl(Fun, [], RandList),
    {Id, _, _} = util:rand_list(NRandList, 2),
    do_refresh_orders(Num - 1, NextId + 1, RandList, [{NextId, Id} | L], [], MustOrders);
do_refresh_orders(Num, NextId, RandList, L, [RandId|Other], MustOrders) ->
    do_refresh_orders(Num - 1, NextId + 1, RandList, [{NextId, RandId} | L], Other, MustOrders).
do_refresh_orders2([], L) -> L;
do_refresh_orders2([{Id, RandId}|Other], L) ->
    RandList = shipping_data:order_rand_list(RandId),
    {OrderId, _} = util:rand_list(RandList, 2),
    Order = to_order_info(Id, OrderId),
    do_refresh_orders2(Other, [Order | L]).
to_order_info(Id, OrderId) ->
    #shipping_order{
        order_id = Id
        ,order_bid = OrderId
    }.

%% @doc 设置订单定时器
set_timer(Role = #role{m_shipping = #m_shipping{do_list = Orders}}) ->
    set_timer(Role, Orders).
set_timer(Role, Orders) ->
    Now = date:unixtime(),
    set_timer(Role, Orders, Now).
set_timer(Role, [], _Now) -> Role;
set_timer(Role, [Order | Rest], Now) ->
    NRole = set_timer(Role, Order, Now),
    set_timer(NRole, Rest, Now);
set_timer(Role, #shipping_order{status = ?shipping_order_status_doing, order_id = OrderId, end_time = EndTime}, Now) ->
    Timeout = max(EndTime - Now, 1),
    Timer = #timer{id = {shipping_order, OrderId}, timeout = Timeout * 1000, m = ?MODULE, f = order_timeout, a = [OrderId]},
    role_timer:set(Timer, Role);
set_timer(Role, _Order, _Now) ->
    Role.

%% @doc 删除定时器
del_timer(Role, OrderId) ->
    role_timer:del({shipping_order, OrderId}, Role).

%% @doc 推送订单状态刷新
push_order_ref(Role, Order) ->
    role:pack_send(Role, 23801, {Order}),
    ok.

%% @doc 推送远航信息
push_shipping_info(Role = #role{m_shipping = #m_shipping{free_list = FList, do_list = Orders, free_times = FTime, coin_times = CTime}}) ->
    role:pack_send(Role, 23800, {FList ++ Orders, FTime, CTime}),
    ok.

%% @doc 检查派遣伙伴满足的增益条件ID
check_gain_cond([], _Ptns) -> true;
check_gain_cond([Data | Rest], Ptns) ->
    case check_gain_cond2(Data, Ptns) of
        true ->
            check_gain_cond(Rest, Ptns);
        _ ->
            {false, ?T("派遣条件未达成")}
    end.

check_gain_cond2({partner_star, Star, Num}, Ptns) -> % 队伍包含X个X星以上的英雄
    Len = length([1 || #partner{star = PtnStar} <- Ptns, PtnStar >= Star]),
    Len >= Num;
check_gain_cond2({partner_camp_type, CampType, Num}, Ptns) -> % 队伍包含X个X阵营的英雄
    Len = length([1 || #partner{camp_type = CampTypeT} <- Ptns, CampTypeT == CampType]),
    Len >= Num;
check_gain_cond2(Unknow, _Ptns) ->
    ?ERR("未知的派遣条件:~w", [Unknow]),
    {false, ?T("未知的派遣条件")}.

%% @doc 检查接订单参数
checkout_arge(#role{lev = Lev, name = RoleName, partner_bag = #partner_bag{partner_list = PL}, m_shipping = #m_shipping{free_list = List, do_list = DoList}}, OrderId, PartnerIds) ->
    DoP = lists:flatten([Temp || #shipping_order{assign_ids = Temp}<- DoList]),
    LimitLev = shipping_data:get_const(guild_lev),
    case Lev >= shipping_data:get_const(guild_lev) of
        true ->
            case lists:keyfind(OrderId, #shipping_order.order_id, List) of
                Order = #shipping_order{order_bid = OrderBid, status = ?shipping_order_status_none} ->
                    LimitNum = shipping_data:get_order_limit_num(OrderBid),
                    case check_sail_partner(PartnerIds, DoP, PL, [], RoleName) of
                        {false, Msg} ->
                            {false, Msg};
                        _ when length(PartnerIds) > LimitNum ->
                            {false, ?T("派遣英雄数超出上限")};
                        {ok, Pnts} ->
                            {ok, Pnts, Order}
                    end;
                #shipping_order{} ->
                    {false, ?T("该订单已领取")};
                _ ->
                    {false, ?T("没有该订单")}
            end;
        _ ->
            {false, util:fbin(?T("~w级开启该功能"), [LimitLev])}
    end.

%% @doc 检查接订单的伙伴
check_sail_partner([], _AssignIds, _Partners, Acc, _RoleName) ->
    {ok, Acc};
check_sail_partner([PartnerId | Rest], AssignIds, Partners, Acc, RoleName) ->
    case lists:keyfind(PartnerId, #partner.id, Partners) of
        P = #partner{name = Name} ->
            case lists:member(PartnerId, AssignIds) of
                false ->
                    check_sail_partner(Rest, AssignIds, Partners, [P | Acc], RoleName);
                _ ->
                    {false, util:fbin(?T("~ts正在其它派遣队伍中进行护送"), [Name])}
            end;
        _ ->
            ?ERR("[~ts]客户端数据含有不存在的英雄id:~w", [RoleName, PartnerId]),
            {false, ?T("护送的英雄太懒，不愿前往")}
    end.

%% 是否活动期间
is_open_holiday(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7003_rank_shipping, ?hd_97003_rank_shipping, ?hd_997003_rank_shipping]) of
        #holiday{end_time = EndTime} ->
            case EndTime - date:unixtime() - ?day_s > 0 of
                true -> 1;
                _ -> 0
            end;
        _ -> 0
    end.

%% GM命令测试远航刷新
gm_test_refresh(_Role, Num, {BidL, QualityL}) when Num =< 0->
    {BidL, QualityL};
gm_test_refresh(Role = #role{m_shipping = MShipping = #m_shipping{rand_counts = RandCounts, apear_list = ApearList, all_times = AllTime, free_times = DayFreeCount, day_times = DayCount}}, Num, Result) ->
    {NewOrders, NewNextId, RandIds} = do_refresh_orders(Role, ?false),
    NewApearList = do_add_apear_count(RandIds, ApearList),
    NewRandCounts = do_add_rand_counts(RandIds, RandCounts),
    NewMShipping = MShipping#m_shipping{rand_counts = NewRandCounts, free_list = NewOrders, apear_list = NewApearList, next_order_id = NewNextId, all_times = AllTime+1, day_times = DayCount+1, free_times = DayFreeCount+1},
    Role1 = Role#role{m_shipping = NewMShipping},
    Fun = fun(#shipping_order{order_bid = Bid}, {BidL, QualityL}) ->
            Quality = shipping_data:get_order_quality(Bid),
            {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
            {_, Num2} = list_util:keyfind(Quality, 1, QualityL, {Quality, 0}),
            NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
            NewQualityL = lists:keystore(Quality, 1, QualityL, {Quality, Num2 + 1}),
            {NewBidL, NewQualityL}
        end,

    NewResult = lists:foldl(Fun, Result, NewOrders),
    gm_test_refresh(Role1, Num-1, NewResult).
