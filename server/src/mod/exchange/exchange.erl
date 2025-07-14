%%----------------------------------------------------
%% 商城
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(exchange).
-export([
    buy_num_list/2            %% %% 当天购买数量列表
    , buy/3                     %% 购买商品
    , auto_buy/3                %% 自动购买
    , mystery/2
    , mystery_refresh/2
    , time_check/1
    , login/1
    , flush/2
    , mystery_buy/5
    , init/0
    , get_ext/2
    , is_mystery/1
    , exchange_soul/2
    , add_exchange_free_num/2
    , gm_test_refresh/4
    , get_holiday_exchange/2
    , holiday_buy/4
    ,get_holiday_buy_num/3
    ,ref_pumpkin_time/0
    ,ref_pumpkin_time/1
    ,get_mystery_free/2
    ,check_refresh_cd/1
]).
-include("common.hrl").
-include("role.hrl").
-include("exchange.hrl").
-include("gain.hrl").
-include("var.hrl").
-include("assets.hrl").
-include("log.hrl").
-include("guild.hrl").
-include("item.hrl").
-include("vip.hrl").
-include("package.hrl").
-include("star.hrl").
-include("trigger.hrl").
-include("partner.hrl").
-include("recruit.hrl").
-include("sky_ladder.hrl").
-include("timer.hrl").
-include("home.hrl").
-include("holiday.hrl").
-include("arena_elite.hrl").

%% @doc 初始化
-spec init() -> #m_shop{}.
init() -> #m_shop{}.

%% @doc 登录处理
-spec login(#role{}) -> #role{}.
login(Role) ->
    Role1 = set_exchange_timer(Role, ?exchange_mystery),
    Role2 = set_exchange_timer(Role1, ?exchange_dial),
    Role3 = set_exchange_timer(Role2, ?exchange_skill),
    Role4 = set_exchange_timer(Role3, ?exchange_arena_cluster),
    Role5 = set_exchange_timer(Role4, ?exchange_home),
    Role6 = ref_arena_cluster_num(Role5),
    Role7 = ref_mystery_price(Role6),
    ref_pumpkin_time(Role7).

%%ref_data(Role) ->
%%    Role1 = misc:five_data_to_zero(Role, ?var_day_five_exhcange_ref_count, ?var_day_exhcange_ref_count),
%%    Role2 = misc:five_data_to_zero(Role1, ?var_day_five_soul_ref_count, ?var_day_soul_ref_count),
%%    Role3 = misc:five_data_to_zero(Role2, ?var_day_five_dial_ref_count, ?var_day_dial_ref_count),
%%    Role4 = misc:five_data_to_zero(Role3, ?var_day_exchange, ?var_day_exchange),
%%    Role4.

%% 跨服竞技场的格子由6个转换为7个，给人家刷新一下
ref_arena_cluster_num(Role = #role{m_exchange = #m_shop{items = Items}}) ->
    case lists:keyfind(?exchange_arena_cluster, 1, Items) of
        {_, List} ->
            case length(List) =/= ?exchange_arena_cluster_def of
                true ->
                    {NewRole, _, _} = do_first_rand(Role, ?exchange_arena_cluster),
                    NewRole;
                _ ->
                    Role
            end;
        _ -> %% 若尚未开启，则不管
            Role
    end.

%% 给人家把南瓜机的次数给补了,因为提前开了一天活动导致购买次数没刷新
ref_pumpkin_time() ->
    role_group:apply(world, {?MODULE, ref_pumpkin_time, []}),
    ok.
ref_pumpkin_time(Role = #role{id = {_, SrvId}}) ->
    case lists:member(SrvId, [<<"dev_1">>, <<"release2_2">>, <<"symlf_1">>, <<"symlf_2">>, <<"symlf_3">>, <<"symlf_4">>, <<"symlf_5">>, <<"symlf_6">>]) of
        true ->
            case var:get_var(Role, other, ?var_other_monopoly_exchange_return, 0) of
                0 ->
                    case exchange_data:get_by_eid(80008) of
                        Data = #exchange_data{} ->
                            BuyNum = get_buy_num(Data, Role),
                            Role1 = var:set_var(Role, other, ?var_other_monopoly_exchange_return, max(1, BuyNum)),
                            Role2 = add_buy_num(Data, Role1, 0),
                            {ok, Role2};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 积分商城定时结束处理
-spec time_check(#role{}) -> {ok, #role{}}.
time_check(Role) ->
    role:pack_send(13404, []),
    {ok, Role}.

%% @doc 判断一个商城类型是不是神秘商城类型的
-spec is_mystery(pos_integer()) -> true | false.
is_mystery(Type) ->
    lists:member(Type, ?exchange_refs).

%% @doc 获取商品附加信息
-spec get_ext(#role{}, pos_integer()) -> list().
get_ext(Role = #role{m_exchange = #m_shop{expire_list = ExpireList}}, EId) ->
    case exchange_data:get_by_eid(EId) of
        #exchange_data{goods_type = ?exchange_goods_type_gift_expire} ->
            case lists:keyfind(EId, #exchange_expire_gift.eid, ExpireList) of
                #exchange_expire_gift{timeout = Timeout} ->
                    [{?exchange_goods_ext_gift_expire, Timeout}];
                _ ->
                    []
            end;
        #exchange_data{limit_week = LimitWeek} when LimitWeek > 0 ->
            Num = exchange_lib:get_tmp_week(Role, EId),
            [{?exchange_goods_ext_week_count, Num}];
        #exchange_data{limit_day = LimitDay} when LimitDay > 0 ->
            Num = exchange_lib:get_val(Role, EId),
            [{?exchange_goods_ext_day_count, Num}];
        #exchange_data{limit_month = LimitMonth} when LimitMonth > 0 ->
            Num = exchange_lib:get_tmp_month(Role, EId),
            [{?exchange_goods_ext_month_count, Num}];
        #exchange_data{limit_count = LimitCount} when LimitCount > 0 ->
            Num = exchange_lib:get_tmp_other(Role, EId),
            [{?exchange_goods_ext_role_count, Num}];
        #exchange_data{} ->
            []
    end.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%                积分商城处理                     %%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%% @doc 获取当天购买数量
-spec buy_num_list(#role{}, pos_integer()) -> [tuple()].
buy_num_list(Role, Type) ->
    TypeList = exchange_data:list_by_type(Type),
    case check_open(Role, Type) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            buy_num_list_f1(TypeList, Role, [])
    end.
check_open(#role{lev = Lev, m_star_tower = #m_star_tower{max_tower = MaxTower}}, Type) ->
    OpenLv = exchange_data:get_const(open_gold_lev),
    case OpenLv > Lev of
        true ->
            {false, ?T("等级不足")};
        _ ->
            case exchange_data:get_limit_open(Type) of
                [{star_power, Limit}|_] when MaxTower < Limit ->
                    {false, util:fbin(?T("星命塔通关~w层开启"), [Limit])};
                _ -> true
            end
    end.

buy_num_list_f1([], _Role, Acc) -> Acc;
buy_num_list_f1(
    [#exchange_data{goods_type = ?exchange_goods_type_gift_expire, id = EId} | TypeList],
    Role = #role{m_exchange = #m_shop{expire_list = List}},
    Acc
) ->
    NewAcc =  case lists:keyfind(EId, #exchange_expire_gift.eid, List) of
                  #exchange_expire_gift{timeout = Timeout} ->
                      [{EId, [{?exchange_goods_ext_gift_expire, Timeout}]} | Acc];
                  _ -> Acc
              end,
    buy_num_list_f1(TypeList, Role, NewAcc);
buy_num_list_f1([E|TypeList], Role, Acc) ->
    Num = get_buy_num(E, Role),
    NewAcc = set_buy_num(E, Acc, Num),
    buy_num_list_f1(TypeList, Role, NewAcc).

%% @doc 购买
-spec buy(#role{}, pos_integer(), pos_integer()) -> {ok, bitstring(), #role{}} | {error, bitstring()}.
buy(_Role, _EId, ENum) when ENum < 1 orelse ENum > 999 ->
    {false, ?T("无效的购买数量")};
buy(Role, EId, ENum) ->
    do_buy([data, is_holiday, expire, buy_num, buy_lev, limit_lev, limit_vip, limit_rank, limit_soft, limit_dun_heaven, limit_but_monopoly, finish], Role, #{eid => EId, enum => ENum, is_holiday => false}).

%% @doc 自动购买
-spec auto_buy(#role{}, pos_integer(), pos_integer()) -> {ok, bitstring(), #role{}} | {error, bitstring()}.
auto_buy(Role, _EId, 0) ->
    {ok, Role};
auto_buy(_Role, _EId, ENum) when ENum < 1 orelse ENum > 999 ->
    {false, ?T("无效的购买数量")};
auto_buy(Role, EId, ENum) ->
    do_buy([data, is_holiday, expire, buy_num, buy_lev, limit_lev, limit_vip, limit_rank, limit_soft, limit_dun_heaven, limit_but_monopoly, auto_buy], Role, #{eid => EId, enum => ENum, is_holiday => false}).

%% @doc 活动购买
-spec holiday_buy(#role{}, pos_integer(), pos_integer(), #holiday{}) -> {ok, bitstring(), #role{}} | {error, bitstring()}.
holiday_buy(_Role, _EId, ENum, _Holiday) when ENum < 1 orelse ENum > 999 ->
    {false, ?T("无效的购买数量")};
holiday_buy(Role, EId, ENum, Holiday) ->
    do_buy([data, is_holiday, expire, hd_buy_num, buy_lev, limit_lev, limit_vip, limit_rank, limit_soft, limit_dun_heaven, limit_but_monopoly, holiday_finish], Role, #{eid => EId, enum => ENum, holiday => Holiday, is_holiday => true}).


do_buy([data|Other], Role, Cache = #{eid := EId}) ->
    case exchange_data:get_by_eid(EId) of
        undefined -> {false, ?T("物品不存在，请稍后重试")};
        Exchange -> do_buy(Other, Role, Cache#{exchange_data => Exchange})
    end;
do_buy([expire|Other], Role, Cache = #{exchange_data := Exchange, enum := ENum}) ->
    case check_buy_cond(Role, Exchange, ENum) of
        {error, Msg} -> {false, Msg};
        _ -> do_buy(Other, Role, Cache)
    end;
do_buy([is_holiday|Other], Role, Cache = #{exchange_data := #exchange_data{type = Type}, is_holiday := Flag}) ->
    if
        Type == 80 andalso Flag ->      %% 暂时只有80商店是活动商城，防止调用混乱
            do_buy(Other, Role, Cache);
        Type =/= 80 andalso not Flag ->
            do_buy(Other, Role, Cache);
        true ->
            {false, ?T("无法使用该方式购买")}
    end;
do_buy([buy_num|Other], Role, Cache = #{exchange_data := Exchange, enum := ENum}) ->
    LimitCount = get_limit_num(Exchange),
    BuyNum = get_buy_num(Exchange, Role),
    case (BuyNum + ENum) > LimitCount andalso LimitCount>0 of
        true -> get_msg(Exchange);
        _ -> do_buy(Other, Role, Cache#{buy_num => BuyNum})
    end;
do_buy([hd_buy_num|Other], Role, Cache = #{exchange_data := Exchange, enum := ENum, holiday := Holiday}) ->
    LimitCount = get_limit_num(Exchange),
    BuyNum = get_hd_buy_num(Exchange, Role, Holiday),
    case (BuyNum + ENum) > LimitCount andalso LimitCount>0 of
        true -> get_msg(Exchange);
        _ -> do_buy(Other, Role, Cache#{buy_num => BuyNum})
    end;
do_buy([buy_lev|Other], Role, Cache = #{exchange_data := #exchange_data{glev = LimitGlev, lev = Lev, arena_elite_lev = Elitelev}})   ->
    case check_lev_type(Role, [{glev, LimitGlev}, {arena_elite_lev, Elitelev}, {lev, Lev}]) of
        {false, Msg} -> {false, Msg};
        _ -> do_buy(Other, Role, Cache)
    end;
do_buy([limit_lev|Other], Role = #role{lev = RLev}, Cache = #{exchange_data := #exchange_data{type = Type}}) ->
    OpenLev = get_open_lev(Type),
    case RLev > OpenLev of
        false -> {false, ?T("未达到该商城开放等级")};
        _ -> do_buy(Other, Role, Cache)
    end;
do_buy([limit_rank|Other], Role = #role{m_sky_ladder = #m_sky_ladder{best_rank = BestRank}}, Cache = #{exchange_data := #exchange_data{limit_rank = Rank}}) ->
    case Rank > 0 andalso (BestRank =:= 0 orelse BestRank > Rank) of
        true -> {false, ?T("未达到该物品的可购买段位")};
        _ -> do_buy(Other, Role, Cache)
    end;
do_buy([limit_soft|Other], Role = #role{m_home = #m_home{max_soft = MaxSoft}}, Cache = #{exchange_data := #exchange_data{limit_soft = LimitSoft}}) ->
    case LimitSoft > 0 andalso  LimitSoft > MaxSoft of
        true -> {false, util:fbin(?T("舒适度达到~w可购买"), [LimitSoft])};
        _ -> do_buy(Other, Role, Cache)
    end;
do_buy([limit_vip|Other], Role = #role{m_vip = #m_vip{lev = Vip}}, Cache = #{exchange_data := #exchange_data{limit_vip = LimitVip}}) ->
    case Vip < LimitVip of
        true -> {false, util:fbin(?T("VIP~w以上可购买"), [LimitVip])};
        _ -> do_buy(Other, Role, Cache)
    end;
do_buy([limit_dun_heaven|Other], Role, Cache = #{exchange_data := #exchange_data{buy_condit = BuyCondit}}) ->
%%    case BuyCondit =:= 0 orelse dungeon_heaven_lib:check_dun_finish(Role, BuyCondit)  of
    case BuyCondit =:= 0 orelse holy_eqm_lottery:check_holy_score(Role, BuyCondit)  of
        true -> do_buy(Other, Role, Cache);
        _ ->
            {false, ?T("需要战力前五英雄的神装总评分未达要求，不可购买")}
%%            case dungeon_heaven_data:get_chapter_by_dun_id(BuyCondit) of
%%                {ChapterId, OrderId} -> {false, util:fbin(?T("通关~w章~w关可购买"), [ChapterId, OrderId])};
%%                _ -> {false, ?T("通关指定关卡可购买")}
%%            end
    end;
do_buy([limit_but_monopoly|Other], Role, Cache = #{exchange_data := #exchange_data{buy_stage = Stage}}) ->
    case Stage =:= 0 orelse monopoly_maps:check_stage_finish(Role, Stage)  of
        true -> do_buy(Other, Role, Cache);
        _ ->
             {false, util:fbin(?T("解锁第~w阶段可购买"), [Stage])}
    end;
do_buy([auto_buy|_], Role, #{enum := ENum, eid := EId, exchange_data := Exchange, buy_num := BuyNum}) ->
    Price       = Exchange#exchange_data.price,
    Label       = Exchange#exchange_data.label,
    PayType     = Exchange#exchange_data.pay_type,
    ItemBid     = Exchange#exchange_data.item_bid,
    Type        = Exchange#exchange_data.type,
    ItemNum     = Exchange#exchange_data.item_num,
    Discount    = Exchange#exchange_data.discount,
    NewPrice = case is_integer(Label) andalso Label =/= 0 of
                   true ->
                       Discount;
                   _ ->
                       Price
               end,
    SumPrice = ENum * NewPrice,
    Loss = format:val_to_loss([{PayType, SumPrice}], exchange_buy),
    case role_gain:do(Role, Loss) of
        {false, #loss{msg = Msg}} -> {false, Msg};
        {ok, NewRole} ->
            LogType = get_log_exchange_name(Type),
            log:log_gain(Loss, Role, NewRole, LogType, util:fbin("商城自动购买:~w", [EId])),
            log:save(shop, {NewRole, LogType, ItemBid, ENum*ItemNum, PayType, SumPrice, util:fbin("商城自动购买:~w", [EId])}),
            NewRole2 = add_buy_num(Exchange, NewRole, BuyNum+ENum),
            {ok, NewRole2}
    end;
do_buy([finish|_], Role, #{enum := ENum, eid := EId, exchange_data := Exchange, buy_num := BuyNum}) ->
    Price       = Exchange#exchange_data.price,
    Label       = Exchange#exchange_data.label,
    PayType     = Exchange#exchange_data.pay_type,
    ItemBid     = Exchange#exchange_data.item_bid,
    Type        = Exchange#exchange_data.type,
    ItemNum     = Exchange#exchange_data.item_num,
    Discount    = Exchange#exchange_data.discount,
    NewPrice = case is_integer(Label) andalso Label =/= 0 of
                   true ->
                       Discount;
                   _ ->
                       Price
               end,
    SumPrice = ENum * NewPrice,
    Loss = format:val_to_loss([{PayType, SumPrice}], exchange_buy),
    case role_gain:do(Role, Loss) of
        {false, #loss{msg = Msg}} -> {false, Msg};
        {ok, NRole} ->
            ItemTempList = [{ItemBid, ENum*ItemNum}],
            GL = format:val_to_gain(ItemTempList, exchange_buy),
            Result =
            case lists:member(Type, ?exchange_buy_with_notice) of
                true -> role_gain:do_notice(NRole, GL);
                _ -> role_gain:do_notice(NRole, GL, #gain_loss_opts{type = ?gain_notice_text})
            end,
            case Result of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NewRole} ->
                    LogType = get_log_exchange_name(Type),
                    log:log_gain(Loss++GL, Role, NewRole, LogType, util:fbin("商城购买:~w", [EId])),
                    log:save(shop, {NewRole, LogType, ItemBid, ENum*ItemNum, PayType, SumPrice, util:fbin("商城购买:~w", [EId])}),
                    NewRole2 = add_buy_num(Exchange, NewRole, BuyNum+ENum),
                    NewRole3 = role_trigger:fire(#evt_exchange{type = Type}, NewRole2),
                    {ok, NewRole3}
            end
    end;
do_buy([holiday_finish|_], Role, #{enum := ENum, eid := EId, exchange_data := Exchange, buy_num := BuyNum,
    holiday := Holiday}) ->
    Price       = Exchange#exchange_data.price,
    Label       = Exchange#exchange_data.label,
    PayType     = Exchange#exchange_data.pay_type,
    ItemBid     = Exchange#exchange_data.item_bid,
    Type        = Exchange#exchange_data.type,
    ItemNum     = Exchange#exchange_data.item_num,
    Discount    = Exchange#exchange_data.discount,
    NewPrice = case is_integer(Label) andalso Label =/= 0 of
                   true ->
                       Discount;
                   _ ->
                       Price
               end,
    SumPrice = ENum * NewPrice,
    Flag = if
               is_atom(PayType) -> exchange_buy;
               true ->
                   case item_data:get(PayType) of
                       #item_base{gain_type = ?item_gain_type_to_holiday} -> holiday_item;  %% 活动道具用活动消耗
                       _ -> exchange_buy
                   end
           end,
    Loss = format:val_to_loss([{PayType, SumPrice}], Flag),
    ItemTempList = [{ItemBid, ENum*ItemNum}],
    GL = format:val_to_gain(ItemTempList, exchange_buy),
    case role_gain:do_notice(Role, Loss ++ GL) of
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, NewRole} ->
            LogType = get_log_exchange_name(Type),
            log:log_gain(Loss++GL, Role, NewRole, LogType, util:fbin("商城购买:~w", [EId])),
            log:save(shop, {NewRole, LogType, ItemBid, ENum*ItemNum, PayType, SumPrice, util:fbin("商城购买:~w", [EId])}),
            NewRole2 = add_hd_buy_num(Exchange, NewRole, BuyNum+ENum, Holiday),
            NewRole3 = role_trigger:fire(#evt_exchange{type = Type}, NewRole2),
            {ok, NewRole3}
    end.


%% @doc 检查购买条件
check_buy_cond(#role{m_exchange = #m_shop{expire_list = List}}, #exchange_data{goods_type = ?exchange_goods_type_gift_expire, id = EId}, ENum) ->
    case lists:keyfind(EId, #exchange_expire_gift.eid, List) of
        false when ENum =:= 1->
            ok;
        false ->
            {error, ?T("无法购买多个特惠礼包")};
        _ ->
            {error, ?T("您当前已购买了该特惠礼包")}
    end;
check_buy_cond(#role{lev = Lev}, #exchange_data{type = Type}, _ENum) ->
    case exchange_data:get_limit_open(Type) of
        [{lev, Limit}|_] when Lev < Limit ->
            {false, util:fbin(?T("角色等级~w级开启购买"), [Limit])};
        _ -> true
    end.

%% 商品购买等级限制（帮会商城需判断帮会等级购买）
check_lev_type(Role = #role{guild_bag = #guild_bag{id = Id}}, [{glev, LimitGlev} | Other]) ->
    GuildLev = case guild_lib:info(by_id, Id) of
                   {ok, #guild{lev = Lev}} -> Lev;
                   _ -> 0
               end,
    case GuildLev < LimitGlev of
        true -> {false, util:fbin(?T("公会达到~w级才能购买"), [LimitGlev])};
        _ -> check_lev_type(Role, Other)
    end;
check_lev_type(#role{m_arena_elite = #m_arena_elite{lev = MyLev}}, [{arena_elite_lev, Lev} | _Other]) when  is_integer(Lev) andalso MyLev<Lev -> {false, util:fbin(?T("需要段位达~ts及以上"), [arena_elite_data:get_lev_name(Lev)])};
check_lev_type(Role, [{arena_elite_lev, _} | Other]) -> check_lev_type(Role, Other);
check_lev_type(#role{lev = MyLev}, [{lev, {Min, Max}}]) when  MyLev<Min orelse MyLev>=Max -> {false, ?T("不在商品限制等级区间内")};
check_lev_type(#role{lev = MyLev}, [{lev, Lev}]) when  is_integer(Lev) andalso MyLev<Lev -> {false, util:fbin(?T("角色达到~w级才能购买"), [Lev])};
check_lev_type(_, _) -> true.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%                神秘商城处理                     %%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

ref_mystery_price(Role = #role{m_exchange = MShop = #m_shop{items = Items}}) ->
    case lists:keyfind(4, 1, Items) of
        {Type, List} ->
            NewList = do_ref_mystery_price_items(List, []),
            NewItems = lists:keyreplace(Type, 1, Items, {Type, NewList}),
            Role#role{m_exchange = MShop#m_shop{items = NewItems}};
        _ -> 
            Role 
    end.
do_ref_mystery_price_items([], List) ->
    lists:reverse(List);
do_ref_mystery_price_items([I = #exchange_ref{type_type = TypeType, type = Type, item_bid = ItemBid, price = _OldPrice, pay_type = PayType, item_num = ItemNum} | T], List) ->
    case exchange_data:get_rand2({Type, TypeType}) of 
        L = [_ | _] ->
            case [Item || Item = #exchange_ref{item_bid = ItemBid1, item_num = ItemNum1, pay_type = PayType1} <- L, ItemBid1 =:= ItemBid, ItemNum =:= ItemNum1, PayType =:= PayType1] of 
                [#exchange_ref{pay_type = PayType, label = Label, price = Price, discount = Discount, item_num = ItemNum}] ->
                    do_ref_mystery_price_items(T, [I#exchange_ref{price = Price, label = Label, discount = Discount} | List]);
                _ ->
                    do_ref_mystery_price_items(T, [I | List]) 
            end;
        _ ->
            do_ref_mystery_price_items(T, [I | List]) 
    end;
do_ref_mystery_price_items([I | T], List) ->
    do_ref_mystery_price_items(T, [I | List]).

%% @doc 按类型获取一个神秘商城类型的商城数据
-spec mystery(#role{}, pos_integer()) ->  tuple().
mystery(Role = #role{m_exchange = #m_shop{items = Items}}, Type) ->
    Count = get_mystery_count(Role, Type),
    FreeCount = get_mystery_free(Role, Type),
    Num = get_exchange_num(Type),
    TimeOut = get_mystery_refresh_time(Role, Type),
    case lists:keyfind(Type, 1, Items) of
        {_, List} ->
            PushList = mystery_to_push(List, [], Role),
            {ok, Count, FreeCount, Num, TimeOut, PushList, Role};
        _ ->
            {NewRole, PushList, NewTime} = do_first_rand(Role, Type),
            {ok, Count, FreeCount, Num, NewTime, PushList, NewRole}
    end.

gey_mystery_buy_gl(#exchange_ref{price = Price, pay_type = PayType, item_bid = ItemId, discount = Discount, item_num = ItemNum}, ENum) when Discount == 0 ->
    Loss = format:val_to_loss([{PayType, Price * ENum}], mystery_buy),
    GL = format:val_to_gain([{ItemId, ItemNum * ENum}], mystery_buy),
    {Loss, GL};
gey_mystery_buy_gl(#exchange_ref{pay_type = PayType, item_bid = ItemId, discount = Discount, item_num = ItemNum}, ENum) ->
    Loss = format:val_to_loss([{PayType, Discount * ENum}], mystery_buy),
    GL = format:val_to_gain([{ItemId, ItemNum * ENum}], mystery_buy),
    {Loss, GL}.

%% @doc 神秘商城购买
-spec mystery_buy(#role{}, pos_integer(), pos_integer(), pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
mystery_buy(Role = #role{m_exchange = MyChange = #m_shop{items = Items}}, BuyOrder, Type, _BuyType, ENum) when ENum > 0 ->
    case lists:keyfind(Type, 1, Items) of
        {_, List} ->
            case lists:keyfind(BuyOrder, #exchange_ref.order, List) of
                ExchangRef = #exchange_ref{price = Price, pay_type = PayType, item_bid = ItemId, item_num = ItemNum, has_buy = HasBuy, limit_count = LimitCount, discount = Discount} ->
                    TimeCount = get_limit_num(ExchangRef),
                    BuyNum = get_buy_num(ExchangRef, Role),

                    if
                        LimitCount =/= 0 andalso HasBuy >= LimitCount -> {false, ?T("该商品已售罄")};
                        LimitCount =/= 0 andalso (HasBuy + ENum) > LimitCount -> {false, ?T("购买的商品不足")};
                        TimeCount =/= 0 andalso BuyNum >= TimeCount -> {false, ?T("该商品已售罄")};
                        TimeCount =/= 0 andalso (BuyNum + ENum) > TimeCount -> {false, ?T("购买的商品不足")};
                        TimeCount == 0 andalso HasBuy >= 1 -> {false, ?T("该商品已售罄")};   %% 出现过漏配限购，以防万一限制所有物品只能限购一次
                        true ->
                            {Loss, GL} = gey_mystery_buy_gl(ExchangRef, ENum),
                            case role_gain:do_notice(Role, Loss++GL, #gain_loss_opts{type = ?gain_notice_text}) of
                                {ok, Role1} ->
                                    NRole = role_trigger:fire(#evt_mystery_buy{type = Type}, Role1),
                                    LogType = get_log_exchange_name(Type),
                                    log:log_gain(GL++Loss, Role, NRole, LogType, util:fbin("商城购买,商城类型:~w  序号:~w 数量:~w", [Type, BuyOrder, ENum])),
                                    NewPrice = util:if_true(Discount == 0, Price, Discount),
                                    log:save(shop, {NRole, LogType, ItemId, ItemNum, PayType, NewPrice, util:fbin("商城购买,商城类型:~w  序号:~w", [Type, BuyOrder])}),
                                    NewExchangRef = ExchangRef#exchange_ref{has_buy = HasBuy + ENum},
                                    NewList = lists:keystore(BuyOrder, #exchange_ref.order, List, NewExchangRef),
                                    NewItems = lists:keystore(Type, 1, Items, {Type, NewList}),
                                    NewMyChange = MyChange#m_shop{items = NewItems},
                                    NRole0 = NRole#role{m_exchange = NewMyChange},
                                    NRole1 = add_buy_num(ExchangRef, NRole0, BuyNum + ENum),
                                    NewRole = check_all_buy(NRole1, Type),
                                    NewRole1 =
                                    case Type =:= ?exchange_mystery of
                                        true ->
                                            role_trigger:fire([#evt_mystery_mall_buy{}], NewRole);
                                        _ ->
                                            NewRole
                                    end,
                                    {ok, NewRole1};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end
                    end;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("未知的商城类型")}
    end;
mystery_buy(_Role, _BuyOrder, _Type, _BuyType, _ENum) ->
    {false, ?T("未知的商城类型")}.

%% @doc 检测刷新cd
check_refresh_cd(?exchange_soul) ->
    case role_misc:check_cd(soul_13405, 500) of
        true ->
            ok;
        _ ->
            false
            end;
check_refresh_cd(?exchange_mystery) ->
    case role_misc:check_cd(mystery_13405, 500) of
        true ->
            ok;
        _ ->
            false
    end;
check_refresh_cd(?exchange_skill) ->
    case role_misc:check_cd(skill_13405, 500) of
        true ->
            ok;
        _ ->
            false
    end;
check_refresh_cd(?exchange_dial) ->
    case role_misc:check_cd(dial_13405, 500) of
        true ->
            ok;
        _ ->
            false
    end;
check_refresh_cd(?exchange_arena_cluster) ->
    case role_misc:check_cd(cluster_13405, 500) of
        true ->
            ok;
        _ ->
            false
    end;
check_refresh_cd(?exchange_home) ->
    case role_misc:check_cd(home_13405, 500) of
        true ->
            ok;
        _ ->
            false
    end;
check_refresh_cd(_) ->
    ok.

%% @doc 刷新神秘商店
-spec mystery_refresh(#role{}, pos_integer()) -> {ok, pos_integer(), pos_integer(), list(), #role{}}|{false, bitstring()}.
mystery_refresh(Role, Type) ->
    RefCount = get_mystery_count(Role, Type),
    MaxCount = get_ref_max_count(Role, Type),
    FreeRefCount = get_mystery_free(Role, Type),
    case FreeRefCount > 0 of
        true ->
            do_mystery_free_refresh(Role, Type, FreeRefCount);
        _ ->
            case RefCount >= MaxCount of
                true -> {false, ?T("小店已经没有更多存货啦，请凌晨0点后再来刷新")};
                _ ->
%%                    RefItem = get_ref_item(Type),
%%                    Loss = format:val_to_loss([{RefItem, 1}], mystery_refresh),
%%                    case package:fetch(?package_type_bag, RefItem, Role) of
%%                        {ok, #item{quantity = Quantity}} when Quantity >= 1 ->
%%                            case role_gain:do(Role, Loss) of
%%                                {ok, NRole} ->
%%                                    LogType = get_log_exchange_name(Type),
%%                                    log:log_gain(Loss, Role, NRole, LogType, util:fbin("商城刷新, 类型:~w", [Type])),
%%                                    do_mystery_refresh(NRole, Type, RefCount);
%%                                {false, #loss{msg = Msg}} ->
%%                                    {false, Msg}
%%                            end;
%%                        _ ->
                            Expend = get_ref_expend(Type, RefCount),
                            Loss2 = format:val_to_loss(Expend, mystery_refresh),
                            case role_gain:do(Role, Loss2) of
                                {ok, NRole} ->
                                    LogType = get_log_exchange_name(Type),
                                    log:log_gain(Loss2, Role, NRole, LogType, util:fbin("商城刷新, 类型:~w", [Type])),
                                    do_mystery_refresh(NRole, Type, RefCount);
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end
%%                    end
            end
    end.

%% 执行神秘商城刷新
do_mystery_refresh(Role, Type, RefCount) ->
    {NRole, List2, NewTime} = do_rand(Role, Type),
    NewRole = set_mystery_count(NRole, Type, RefCount+1),
    FreeCount = get_mystery_free(NewRole, Type),
    Num = get_exchange_num(Type),
    {ok, RefCount+1, FreeCount, Num, NewTime, List2, NewRole}.

%% 执行神秘商城免费刷新
do_mystery_free_refresh(Role, Type, FreeRefCount) ->
    {NRole, List2, _} = do_rand(Role, Type),
    NewRole = set_mystery_free(NRole, Type, FreeRefCount),
    NewTime = get_mystery_refresh_time(NewRole, Type),
    RefCount = get_mystery_count(NewRole, Type),
    charge_mall:push_point(NewRole),
    RestFreeCount = FreeRefCount - 1,
    Num = get_exchange_num(Type),
    {ok, RefCount, RestFreeCount, Num, NewTime, List2, NewRole}.

do_first_rand(Role = #role{m_exchange = MExchange = #m_shop{items = Items}}, Type = ?exchange_mystery) ->
    RefTime = get_mystery_refresh_time(Role, Type),
    List = exchange_data:first_rand(),
    List2 = mystery_to_push(List, [], Role),
    NewItems = lists:keystore(Type, 1, Items, {Type, List}),
    NRole = Role#role{m_exchange = MExchange#m_shop{items = NewItems}},
    {NRole, List2, RefTime};
do_first_rand(Role, Type) ->
    do_rand(Role, Type).

%% 执行一次商品随机操作
do_rand(Role = #role{m_exchange = MExchange = #m_shop{items = Items}}, Type) ->
    RefTime = get_mystery_refresh_time(Role, Type),
    List = myrand(Type, Role),
    List2 = mystery_to_push(List, [], Role),
    NewItems = lists:keystore(Type, 1, Items, {Type, List}),
    NRole = Role#role{m_exchange = MExchange#m_shop{items = NewItems}},
    {NRole, List2, RefTime}.

%% 转换为协议数据
mystery_to_push([], PushList, _Role) ->
    PushList;
mystery_to_push([ExchangeRef|NList], PushList, Role) ->
    Item = ExchangeRef#exchange_ref.item,
    PayType = ExchangeRef#exchange_ref.pay_type,
    {PayType2, Price2} = ExchangeRef#exchange_ref.pay_type2,
    Discount = ExchangeRef#exchange_ref.discount,
    DiscountType = ExchangeRef#exchange_ref.label,
    HasBuy = ExchangeRef#exchange_ref.has_buy,
    LimitCount = ExchangeRef#exchange_ref.limit_count,
    ItemType = ExchangeRef#exchange_ref.item_type,
    Price = ExchangeRef#exchange_ref.price,
    Order = ExchangeRef#exchange_ref.order,
    ItemId = ExchangeRef#exchange_ref.item_bid,
    ItemNum = ExchangeRef#exchange_ref.item_num,
    LimitDay = ExchangeRef#exchange_ref.limit_day,
    LimitWeek = ExchangeRef#exchange_ref.limit_week,
    LimitMonth = ExchangeRef#exchange_ref.limit_month,
    ItemDesc = ExchangeRef#exchange_ref.item_desc,
    {Scour, AttrList} =
        case Item of
            [] ->
                {0, []};
            _ ->
                {Item#item.all_score, partner_lib:to_cli(Item#item.main_attr)}
        end,
    NewPayType = util:if_true(is_integer(PayType), PayType, item_data:assets_atom2code(PayType)),
    TimeCount = get_limit_num(ExchangeRef),
    NewHasBuy = util:if_true(TimeCount > 0, get_buy_num(ExchangeRef, Role), HasBuy),
    mystery_to_push(NList, [{ItemId, ItemNum, Order, Price, ItemType, NewPayType, NewHasBuy, LimitCount, LimitDay, LimitWeek, LimitMonth, DiscountType, Discount, AttrList, PayType2, Price2, Scour, ItemDesc}|PushList], Role).

%% 神秘商城随机商品处理
myrand(Type, Role) ->
    Num = get_exchange_num(Type),
    myrand(Num, [], 1, Type, Role).

myrand(0, L, _, _Type, _Role) ->
    L;
myrand(Num, L, Order, Type, Role = #role{lev = Lev}) ->
    case do_myrand1(Order, Type, Lev) of
        {false, _Msg} -> myrand(Num - 1, L, Order + 1, Type, Role);
        {ok, RandType} ->
            case  do_myrand2(RandType, Type, Role, Order) of
                {false, _Msg} -> myrand(Num - 1, L, Order + 1, Type, Role);
                ExchangeRefT -> myrand(Num - 1, [ExchangeRefT|L], Order + 1, Type, Role)
            end
    end.
do_myrand1(Order, Type, Lev) ->
    case exchange_data:get_rand1({Order, Type}) of
        [] ->
            ?ERR("商城刷新失败，类型:~w, 位置:~w", [Type, Order]),
            {false, ?T("商城刷新失败, 缺失部分配置")};
        RandListT1 ->
            RandTypeList = [{RandTypeTemp, Pro} || {RandTypeTemp, Pro, {LvMin, LvMax}}<- RandListT1, Lev>=LvMin andalso Lev=<LvMax],
            case list_util:keyrand(RandTypeList, 2) of
                {RandType, _} ->
                    {ok, RandType};
                _ ->
                    ?ERR("商城刷新失败，随机库里没有改等级配置数据,类型:~w, 位置:~w", [Type, Order]),
                    {false, ?T("商城刷新失败, 缺失部分配置")}
            end
    end.
do_myrand2(RandType, Type, Role = #role{lev = Lev}, Order) ->
    RandListTemp = exchange_data:get_rand2({RandType, Type}),

    RandList =
    [ExchangeRef || ExchangeRef = #exchange_ref{lev = {LvMin, LvMax}, assets_range = {AsMin, AsMax}, pay_type = PayType}<- RandListTemp,
    Lev>=LvMin andalso Lev=<LvMax, AsMin =:= -1 orelse (begin As = role_lib:get_assets(PayType, Role), As>=AsMin andalso As=<AsMax end)],
    case list_util:keyrand(RandList, #exchange_ref.pro) of
        undefined ->
            ?ERR("商城刷新失败，随机库里没有改等级配置数据,类型:~w, 随机类型1：~w, 等级: ~w", [Type, RandType, Lev]),
            {false, ?T("商城刷新失败, 缺失部分配置")};
        ExchangeRefT = #exchange_ref{item_bid = ItemId} ->
            Item = case partner_eqm:gen_eqm_item(ItemId) of
                       {true, ItemTemp} -> ItemTemp;
                       _ -> []
                   end,
            ExchangeRefT#exchange_ref{item = Item, order = Order}
    end.

%% 检测商品是否已售罄，若售罄则自动刷新补足
check_all_buy(Role = #role{m_exchange = #m_shop{items = Items}}, Type = ?exchange_soul) ->
    case lists:keyfind(Type, 1, Items) of
        {_, List} ->
            Fun = fun(#exchange_ref{limit_count = LimitCount, has_buy = HasBuy}) ->
                    LimitCount =:= 0 orelse HasBuy >= LimitCount
            end,
            case lists:all(Fun, List) of
                true ->
                    {NRole, _, _} = do_rand(Role, Type),
                    role:redirect(self(), 13403, {Type}),
                    NRole;
                _ -> Role
            end
    end;
check_all_buy(Role, _) -> Role.

%% @doc 定时刷新
-spec flush(#role{}, pos_integer()) -> {ok, #role{}}.
flush(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList, items = Items}}, Type = ?exchange_dial) ->
    Now = date:unixtime(),
    NextDiff = date:next_diff(exchange_data:get_const(treasure_time)) + Now,
    NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, 0, NextDiff}),
    NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
    NewRole =
    case lists:keyfind(Type, 1, Items) of
        {_, _} ->
            Count = get_mystery_count(NRole, ?exchange_dial),
            FreeCount = get_mystery_free(NRole, ?exchange_dial),
            Num = get_exchange_num(?exchange_dial),
            {NRole1, List, _NewTime} = do_rand(NRole, ?exchange_dial),
            sys_conn:pack_send(13403, {Type, ?true, <<>>, Count, FreeCount, Num, NextDiff, List}),
            NRole1;
        _ ->  %% 若没有刷新过，则不做处理，保证第一次刷新是读表的固定物品
            NRole
    end,
    Timer = #timer{id = {flush_exchange, Type}, m = ?MODULE, f = flush, a = [Type], timeout = max(4, NextDiff - Now) * 1000},
    {ok, role_timer:set(Timer, NewRole)};
flush(Role, _) ->
    {ok, Role}.

%% 增加免费刷新次数
-spec add_exchange_free_num(#role{}, pos_integer()) -> {ok, #role{}}.
add_exchange_free_num(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type)
    when Type == ?exchange_home orelse Type == ?exchange_arena_cluster orelse Type == ?exchange_skill orelse Type == ?exchange_mystery ->
    Now = date:unixtime(),
    Interval = if
                   Type == ?exchange_skill ->  exchange_data:get_const(skill_recovery);
                   Type == ?exchange_arena_cluster -> exchange_data:get_const(cluster_recovery);
                   Type == ?exchange_home -> exchange_data:get_const(furniture_recovery);
                   Type == ?exchange_mystery -> exchange_data:get_const(number_recovery)
               end,
    MaxFreeNum = if
                   Type == ?exchange_skill ->  exchange_data:get_const(skill_refresh_free);
                   Type == ?exchange_arena_cluster -> exchange_data:get_const(cluster_refresh_free);
                   Type == ?exchange_home -> exchange_data:get_const(furniture_refresh_free);
                   Type == ?exchange_mystery ->   exchange_data:get_const(max_free_times)
               end,
    RefNum = get_mystery_count(Role, Type),
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, Num, RefTime} ->
            AddNum = (Now - RefTime + Interval) div Interval,
            RestTime = (Now - RefTime) rem Interval,
            NewNum = min(MaxFreeNum, Num + AddNum),
            NewRefTime = util:if_true(NewNum >= MaxFreeNum, 0,  Now + Interval - RestTime),
            NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, NewNum, NewRefTime}),
            NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
            sys_conn:pack_send(13420, {Type, RefNum, NewNum, NewRefTime}),
            charge_mall:push_point(NRole),
            case NewRefTime > 0 of
                true ->
                    Timer = #timer{id = {add_exchange_free_num, Type}, m = ?MODULE, f = add_exchange_free_num, a = [Type], timeout = max(3, NewRefTime - Now) * 1000},
                    {ok, role_timer:set(Timer, NRole)};
                _ ->
                    {ok, NRole}
            end;
        _ ->
            NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, MaxFreeNum, 0}),
            NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
            {ok, NRole}
    end;
add_exchange_free_num(Role, _) ->  {ok, Role}.

%% 神秘商店设置特殊定时器
set_exchange_timer(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_dial) ->
    Now = date:unixtime(),
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, _, NextRefTime} ->
            role_timer:set(#timer{id = {flush_exchange, Type}, m = ?MODULE, f = flush, a = [Type], timeout = max(4, NextRefTime - Now) * 1000}, Role);
        _ ->
            NextDiff = date:next_diff(exchange_data:get_const(treasure_time)),
            NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, 0, Now + NextDiff}),
            NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
            role_timer:set(#timer{id = {flush_exchange, Type}, m = ?MODULE, f = flush, a = [Type], timeout = max(4, NextDiff) * 1000}, NRole)
    end;
set_exchange_timer(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type)
    when Type == ?exchange_home orelse Type == ?exchange_arena_cluster orelse Type == ?exchange_skill orelse Type == ?exchange_mystery ->
    MaxFreeNum = if
                   Type == ?exchange_skill ->  exchange_data:get_const(skill_refresh_free);
                   Type == ?exchange_arena_cluster -> exchange_data:get_const(cluster_refresh_free);
                   Type == ?exchange_home -> exchange_data:get_const(furniture_refresh_free);
                   Type == ?exchange_mystery -> exchange_data:get_const(max_free_times)
               end,
    Now = date:unixtime(),
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, Num, _} when Num >= MaxFreeNum -> Role;
        {_, _, NextRefTime} ->
            role_timer:set(#timer{id = {add_exchange_free_num, Type}, m = ?MODULE, f = add_exchange_free_num, a = [Type], timeout = max(3, NextRefTime - Now) * 1000}, Role);
        _ ->
            NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, MaxFreeNum, 0}),
            Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}}
    end;
set_exchange_timer(Role, _) -> Role.

%% 神秘商城获取初始格子数
get_exchange_num(?exchange_mystery) -> ?exchange_mall_def;
get_exchange_num(?exchange_soul)    -> ?exchange_soul_def;
get_exchange_num(?exchange_dial)    -> ?exchange_dial_def;
get_exchange_num(?exchange_skill)    -> ?exchange_skill_def;
get_exchange_num(?exchange_arena_cluster)    -> ?exchange_arena_cluster_def;
get_exchange_num(?exchange_home)    -> ?exchange_home_def;
get_exchange_num(_)                 -> 0.

%% 神秘商城获取每日刷新次数
get_mystery_count(Role, ?exchange_mystery) -> var:get_var(Role, day, ?var_day_exhcange_ref_count, 0);
get_mystery_count(Role, ?exchange_soul) -> var:get_var(Role, day, ?var_day_soul_ref_count, 0);
get_mystery_count(Role, ?exchange_dial) -> var:get_var(Role, day, ?var_day_dial_ref_count, 0);
get_mystery_count(Role, ?exchange_skill) -> var:get_var(Role, day, ?var_day_skill_ref_count, 0);
get_mystery_count(Role, ?exchange_arena_cluster) -> var:get_var(Role, day, ?var_day_arena_cluster_ref_count, 0);
get_mystery_count(Role, ?exchange_home) -> var:get_var(Role, day, ?var_day_home_ref_count, 0);
get_mystery_count(_Role, _) -> 0.

%% 神秘商城设置每日刷新次数
set_mystery_count(Role, ?exchange_mystery, RefCount) -> var:set_var(Role, day, ?var_day_exhcange_ref_count, RefCount);
set_mystery_count(Role, ?exchange_soul, RefCount) -> var:set_var(Role, day, ?var_day_soul_ref_count, RefCount);
set_mystery_count(Role, ?exchange_dial, RefCount) -> var:set_var(Role, day, ?var_day_dial_ref_count, RefCount);
set_mystery_count(Role, ?exchange_skill, RefCount) -> var:set_var(Role, day, ?var_day_skill_ref_count, RefCount);
set_mystery_count(Role, ?exchange_arena_cluster, RefCount) -> var:set_var(Role, day, ?var_day_arena_cluster_ref_count, RefCount);
set_mystery_count(Role, ?exchange_home, RefCount) -> var:set_var(Role, day, ?var_day_home_ref_count, RefCount);
set_mystery_count(Role, _Type, _RefCount) -> Role.

%% 神秘商城获取可刷新次数
get_ref_max_count(_Role, ?exchange_mystery) -> exchange_data:get_const(maximum_number);
get_ref_max_count(_Role, ?exchange_skill) -> exchange_data:get_const(skill_refresh_number);
get_ref_max_count(_Role, ?exchange_arena_cluster) -> exchange_data:get_const(cluster_refresh_number);
get_ref_max_count(_Role, ?exchange_home) -> exchange_data:get_const(furniture_refresh_number);
get_ref_max_count(_, _Type) -> 99999.

%% 神秘商城获取刷新道具（暂时没用）
get_ref_item(?exchange_mystery) -> exchange_data:get_const(cost_item);
get_ref_item(_) -> 0.

%% 神秘商城获取刷新消耗
get_ref_expend(Type, _RefCount) -> exchange_data:get_cost_list(Type).
%%    [{T1, min(50, T2 + 10*trunc(RefCount/10))}||{T1, T2}<-exchange_data:get_cost_list(Type)].

%% 神秘商店获取剩余免费刷新次数
get_mystery_free(#role{m_exchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_mystery) ->
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, FreeNum, _} -> FreeNum;
        _ -> exchange_data:get_const(max_free_times)   %% 若没有则初始化刷新次数
    end;
get_mystery_free(#role{m_exchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_skill) ->
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, FreeNum, _} -> FreeNum;
        _ -> exchange_data:get_const(skill_refresh_free)   %% 若没有则初始化刷新次数
    end;
get_mystery_free(#role{m_exchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_arena_cluster) ->
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, FreeNum, _} -> FreeNum;
        _ -> exchange_data:get_const(cluster_refresh_free)   %% 若没有则初始化刷新次数
    end;
get_mystery_free(#role{m_exchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_home) ->
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, FreeNum, _} -> FreeNum;
        _ -> exchange_data:get_const(furniture_refresh_free)   %% 若没有则初始化刷新次数
    end;
get_mystery_free(_Role, _) -> 0.

%% 神秘商店获取刷新时间
get_mystery_refresh_time(_Role, ?exchange_dial) ->  date:next_diff(exchange_data:get_const(treasure_time)) + date:unixtime();
get_mystery_refresh_time(#role{m_exchange = #m_shop{ref_time_list = RefTimeList}}, Type)
    when Type == ?exchange_home orelse Type == ?exchange_arena_cluster orelse Type == ?exchange_skill orelse Type == ?exchange_mystery ->
    case lists:keyfind(Type, 1, RefTimeList) of
        {_, _, RefTime} -> RefTime;
        _ -> 0
    end;
get_mystery_refresh_time(_, _) -> 0.

%% 消耗神秘商店免费刷新次数
set_mystery_free(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_mystery, RefCount) ->
    OldRefTime = get_mystery_refresh_time(Role, Type),
    RefTime = util:if_true(OldRefTime > 0, OldRefTime, date:unixtime() + exchange_data:get_const(number_recovery)),
    NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, RefCount - 1, RefTime}),
    NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
    set_exchange_timer(NRole, Type);
set_mystery_free(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_skill, RefCount) ->
    OldRefTime = get_mystery_refresh_time(Role, Type),
    RefTime = util:if_true(OldRefTime > 0, OldRefTime, date:unixtime() + exchange_data:get_const(skill_recovery)),
    NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, RefCount - 1, RefTime}),
    NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
    set_exchange_timer(NRole, Type);
set_mystery_free(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_arena_cluster, RefCount) ->
    OldRefTime = get_mystery_refresh_time(Role, Type),
    RefTime = util:if_true(OldRefTime > 0, OldRefTime, date:unixtime() + exchange_data:get_const(cluster_recovery)),
    NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, RefCount - 1, RefTime}),
    NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
    set_exchange_timer(NRole, Type);
set_mystery_free(Role = #role{m_exchange = MExchange = #m_shop{ref_time_list = RefTimeList}}, Type = ?exchange_home, RefCount) ->
    OldRefTime = get_mystery_refresh_time(Role, Type),
    RefTime = util:if_true(OldRefTime > 0, OldRefTime, date:unixtime() + exchange_data:get_const(furniture_recovery)),
    NewRefTimeList = lists:keystore(Type, 1, RefTimeList, {Type, RefCount - 1, RefTime}),
    NRole = Role#role{m_exchange = MExchange#m_shop{ref_time_list = NewRefTimeList}},
    set_exchange_timer(NRole, Type);
set_mystery_free(Role, _Type, _RefCount) -> Role.

%% 积分商城加载协议数据
set_buy_num(_, Acc, 0) -> Acc;
set_buy_num(#exchange_data{id = EId, limit_day = LimitDay}, Acc, Num) when LimitDay>0 -> [{EId, [{?exchange_goods_ext_day_count, Num}]} | Acc];
set_buy_num(#exchange_data{id = EId, limit_week = LimitWeek}, Acc, Num) when LimitWeek>0 -> [{EId, [{?exchange_goods_ext_week_count, Num}]} | Acc];
set_buy_num(#exchange_data{id = EId, limit_month = LimitMonth}, Acc, Num) when LimitMonth>0 -> [{EId, [{?exchange_goods_ext_month_count, Num}]} | Acc];
set_buy_num(#exchange_data{id = EId, limit_count = LimitCount}, Acc, Num) when LimitCount>0 -> [{EId, [{?exchange_goods_ext_role_count, Num}]} | Acc];
set_buy_num(_, Acc, _Num) -> Acc.

%% 积分商城获取已购买次数
get_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_day = LimitDay, open_srv_timestamp = TimeStamp}, Role) when LimitDay>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:get_val(Role, EId);
        _ ->
            0
    end;
get_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_week = LimitWeek, open_srv_timestamp = TimeStamp}, Role) when LimitWeek>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:get_tmp_week(Role, EId);
        _ ->
            0
    end;
get_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_month = LimitMonth, open_srv_timestamp = TimeStamp}, Role) when LimitMonth>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:get_tmp_month(Role, EId);
        _ ->
            0
    end;
get_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_count = LimitCount, open_srv_timestamp = TimeStamp}, Role) when LimitCount>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:get_tmp_other(Role, EId);
        _ ->
            0
    end;
get_buy_num(#exchange_data{id = EId, limit_day = LimitDay}, Role) when LimitDay>0 -> exchange_lib:get_val(Role, EId);
get_buy_num(#exchange_data{id = EId, limit_week = LimitWeek}, Role) when LimitWeek>0 -> exchange_lib:get_tmp_week(Role, EId);
get_buy_num(#exchange_data{id = EId, limit_month = LimitMonth}, Role) when LimitMonth>0 -> exchange_lib:get_tmp_month(Role, EId);
get_buy_num(#exchange_data{id = EId, limit_count = LimitCount}, Role) when LimitCount>0 -> exchange_lib:get_tmp_other(Role, EId);
get_buy_num(#exchange_ref{id = EId, limit_day = LimitDay}, Role) when LimitDay>0  -> exchange_lib:get_val(Role, EId);
get_buy_num(#exchange_ref{id = EId, limit_week = LimitWeek}, Role) when LimitWeek>0 -> exchange_lib:get_tmp_week(Role, EId);
get_buy_num(#exchange_ref{id = EId, limit_month = LimitMonth}, Role) when LimitMonth>0 -> exchange_lib:get_tmp_month(Role, EId);
get_buy_num(_, _Role) -> 0.

%% 活动积分商城已购买次数（主要是活动永久限购部分，要储存在活动变量里，不然复开活动会买不了）
get_hd_buy_num(#exchange_data{id = EId, limit_count = LimitCount}, Role, #holiday{camp_id = CampId, bid = Bid}) when LimitCount > 0 ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(EId, Lists, 0),
    Num;
get_hd_buy_num(ExchangeData, Role, _) -> get_buy_num(ExchangeData, Role).

%% 积分商城设置购买数量
add_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_day = LimitDay, open_srv_timestamp = TimeStamp}, Role, Count) when LimitDay>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:set_val(Role, EId, Count);
        _ ->
            Role
    end;
add_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_week = LimitWeek, open_srv_timestamp = TimeStamp}, Role, Count) when LimitWeek>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:set_one_week(Role, EId, Count);
        _ ->
            Role
    end;
add_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_month = LimitMonth, open_srv_timestamp = TimeStamp}, Role, Count) when LimitMonth>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:set_one_month(Role, EId, Count);
        _ ->
            Role
    end;
add_buy_num(#exchange_data{type = ?exchange_arena, id = EId, limit_count = LimitCount, open_srv_timestamp = TimeStamp}, Role, Count) when LimitCount>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            exchange_lib:set_tmp_other(Role, EId, Count);
        _ ->
            Role
    end;
add_buy_num(#exchange_data{id = EId, limit_day = LimitDay}, Role, Count) when LimitDay>0 -> exchange_lib:set_val(Role, EId, Count);
add_buy_num(#exchange_data{id = EId, limit_week = LimitWeek}, Role, Count) when LimitWeek>0 -> exchange_lib:set_one_week(Role, EId, Count);
add_buy_num(#exchange_data{id = EId, limit_month = LimitMonth}, Role, Count) when LimitMonth>0 -> exchange_lib:set_one_month(Role, EId, Count);
add_buy_num(#exchange_data{id = EId, limit_count = LimitCount}, Role, Count) when LimitCount>0 -> exchange_lib:set_tmp_other(Role, EId, Count);
add_buy_num(#exchange_ref{id = EId, limit_day = LimitDay}, Role, Count) when LimitDay>0 -> exchange_lib:set_val(Role, EId, Count);
add_buy_num(#exchange_ref{id = EId, limit_week = LimitWeek}, Role, Count) when LimitWeek>0 -> exchange_lib:set_one_week(Role, EId, Count);
add_buy_num(#exchange_ref{id = EId, limit_month = LimitMonth}, Role, Count) when LimitMonth>0 -> exchange_lib:set_one_month(Role, EId, Count);
add_buy_num(_, Role, _Count) -> Role.

%% 活动积分商城设置购买数量（主要是活动永久限购部分，要储存在活动变量里，不然复开活动会买不了）
add_hd_buy_num(#exchange_data{id = EId, limit_count = LimitCount}, Role, Count, Holiday = #holiday{camp_id = CampId, bid = Bid}) when LimitCount > 0 ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    NewList = lists:keystore(EId, 1, Lists, {EId, Count}),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    holiday_lib:set_tv_val(CampId, Role, NewList, ExpireSec);
add_hd_buy_num(ExchangeData, Role, Count, _) ->add_buy_num(ExchangeData, Role, Count).

%% 积分商城日/周/月限制数量获取
get_limit_num(#exchange_data{type = ?exchange_arena, limit_day = LimitDay, open_srv_timestamp = TimeStamp}) when LimitDay>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            LimitDay;
        _ ->
            0
    end;
get_limit_num(#exchange_data{type = ?exchange_arena, limit_week = LimitWeek, open_srv_timestamp = TimeStamp}) when LimitWeek>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            LimitWeek;
        _ ->
            0
    end;
get_limit_num(#exchange_data{type = ?exchange_arena, limit_month = LimitMonth, open_srv_timestamp = TimeStamp}) when LimitMonth>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            LimitMonth;
        _ ->
            0
    end;
get_limit_num(#exchange_data{type = ?exchange_arena, limit_count = LimitCount, open_srv_timestamp = TimeStamp}) when LimitCount>0 ->
    case game_lib:server_open_time(ms) > TimeStamp of
        true when TimeStamp > 0 ->
            LimitCount;
        _ ->
            0
    end;
get_limit_num(#exchange_data{limit_day = LimitDay}) when LimitDay>0 -> LimitDay;
get_limit_num(#exchange_data{limit_week = LimitWeek}) when LimitWeek>0 -> LimitWeek;
get_limit_num(#exchange_data{limit_month = LimitMonth}) when LimitMonth>0 -> LimitMonth;
get_limit_num(#exchange_data{limit_count = LimitCount}) when LimitCount>0 -> LimitCount;
get_limit_num(#exchange_ref{limit_day = LimitDay}) when LimitDay>0 -> LimitDay;
get_limit_num(#exchange_ref{limit_week = LimitWeek}) when LimitWeek>0 -> LimitWeek;
get_limit_num(#exchange_ref{limit_month = LimitMonth}) when LimitMonth>0 -> LimitMonth;
get_limit_num(_) -> 0.

%% 商城开启等级判断
get_open_lev(1) -> exchange_data:get_const(open_gold_lev);
get_open_lev(2) -> exchange_data:get_const(open_hero_soul_lev);
get_open_lev(3) -> exchange_data:get_const(open_point_lev);
get_open_lev(4) -> exchange_data:get_const(open_secret_lev);
get_open_lev(5) -> exchange_data:get_const(open_guild_lev);
get_open_lev(6) -> exchange_data:get_const(open_arena_cent_lev);
get_open_lev(7) -> exchange_data:get_const(open_god_point_lev);
get_open_lev(9) -> exchange_data:get_const(open_skill_lev);
get_open_lev(_) -> 0.

%% 积分商城购买限制提示信息
get_msg(#exchange_data{limit_day = LimitDay}) when LimitDay>0 -> {false, ?T("当天购买次数超过限制")};
get_msg(#exchange_data{limit_week = LimitWeek}) when LimitWeek>0 -> {false, ?T("购买次数超过周次数限制")};
get_msg(#exchange_data{limit_month = LimitMonth}) when LimitMonth>0 -> {false, ?T("购买次数超过月次数限制")};
get_msg(#exchange_data{limit_count = LimitCount}) when LimitCount>0 -> {false, ?T("购买次数超过限制")};
get_msg(_) -> {false, ?T("购买次数不足")}.

get_log_exchange_name(1) -> ?T("道具商城");
get_log_exchange_name(2) -> ?T("英雄商城");
get_log_exchange_name(3) -> ?T("积分商城");
get_log_exchange_name(4) -> ?T("杂货店");
get_log_exchange_name(5) -> ?T("联盟商城");
get_log_exchange_name(6) -> ?T("竞技商城");
get_log_exchange_name(8) -> ?T("远征商城");
get_log_exchange_name(9) -> ?T("技能商城");
get_log_exchange_name(16) -> ?T("探宝商城");
get_log_exchange_name(17) -> ?T("段位商城");
get_log_exchange_name(18) -> ?T("皮肤商城");
get_log_exchange_name(19) -> ?T("皮肤商城1");
get_log_exchange_name(28) -> ?T("神装商城");
get_log_exchange_name(30) -> ?T("跨服天梯商城");
get_log_exchange_name(31) -> ?T("先知商城");
get_log_exchange_name(34) -> ?T("跨服竞技场商城");
get_log_exchange_name(36) -> ?T("跨服冠军商城");
get_log_exchange_name(37) -> ?T("巅峰商店");
get_log_exchange_name(41) -> ?T("家园家具商城");
get_log_exchange_name(42) -> ?T("家园出行商城");
get_log_exchange_name(43) -> ?T("家园随机商店");
get_log_exchange_name(51) -> ?T("圣羽-英雄商城");
get_log_exchange_name(52) -> ?T("圣羽-神装商城");
get_log_exchange_name(53) -> ?T("英魂商城");
get_log_exchange_name(80) -> ?T("奇境商店");
get_log_exchange_name(_)-> ?T("新增商城").

%% 神格兑换
-spec exchange_soul(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
exchange_soul(_Role, Num) when is_integer(Num) andalso Num =< 0->
    {false, ?T("兑换数量出错")};
exchange_soul(Role, Num) ->
    Cost = util:uceil(Num/10),
    Soul = Cost*10,
    Loss = format:val_to_loss([{?assets_gold, Cost}], exchange_soul),
    GL = format:val_to_gain([{?assets_hero_soul, Soul}], exchange_soul),
    AllGL = Loss ++ GL,
    case role_gain:do(Role, AllGL) of
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {ok, NRole} ->
            log:log_gain(AllGL, Role, NRole, ?log_convert, util:fbin("神格不足兑换:~w", [Num])),
            {ok, NRole}
    end.

%% GM命令测试神秘商店刷新
gm_test_refresh(_Role, _ExchangeType, Num, {BidL, QualityL}) when Num =< 0->
    {BidL, QualityL};
gm_test_refresh(Role, ExchangeType, Num, Result) ->
    List = myrand(ExchangeType, Role),
    Fun = fun(#exchange_ref{item_bid = Bid, type = Type}, {BidL, QualityL}) ->
        {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
        {_, Num2} = list_util:keyfind(Type, 1, QualityL, {Type, 0}),
        NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
        NewQualityL = lists:keystore(Type, 1, QualityL, {Type, Num2 + 1}),
        {NewBidL, NewQualityL}
    end,
    NewResult = lists:foldl(Fun, Result, List),
    gm_test_refresh(Role, ExchangeType, Num-1, NewResult).

%% 获取指定活动商店扩展
get_holiday_exchange(Holiday = #holiday{tbid = ?hd_3040_monopoly}, Role) ->
    TypeList = exchange_data:list_by_type(80),
    Fun =
        fun(ExchangeData = #exchange_data{id = Aim, item_name = BStr, pay_type = PayType, price = ExpendNum, item_bid = ItemBid, item_num = ItemNum, buy_stage = Stage}, Acc) ->
                ExpendId = util:if_true(is_integer(PayType), PayType, item_data:assets_atom2code(PayType)),
                LimitNum = get_limit_num(ExchangeData),
                Num = get_hd_buy_num(ExchangeData, Role, Holiday),
                LimitType = get_limit_type(ExchangeData),
                IsOpen = util:if_true(Stage =:= 0 orelse monopoly_maps:check_stage_finish(Role, Stage), ?true, ?false),
                Extend = [{1, Stage, <<>>}, {2, LimitType, <<>>}, {3, IsOpen, <<>>}],
                [{Aim, BStr, Num, LimitNum, 0, ExpendId, ExpendNum, [{ItemBid, ItemNum}], Extend}|Acc]
        end,
    ExchangeList = lists:foldl(Fun, [], TypeList),
    ExchangeList;
get_holiday_exchange(_, _) -> [].

get_limit_type(#exchange_data{limit_day = LimitDay}) when LimitDay>0 -> 1;
get_limit_type(#exchange_data{limit_week = LimitWeek}) when LimitWeek>0 -> 2;
get_limit_type(#exchange_data{limit_month = LimitMonth}) when LimitMonth>0 -> 3;
get_limit_type(#exchange_data{limit_count = LimitCount}) when LimitCount>0 -> 4;
get_limit_type(_) -> 0.

%% 活动商城购买完后获取已购买次数
get_holiday_buy_num(EId, Role, Holiday = #holiday{tbid = ?hd_3040_monopoly}) ->
    case exchange_data:get_by_eid(EId) of
        ExchangeData = #exchange_data{} ->
            get_hd_buy_num(ExchangeData, Role, Holiday);
        _ ->
            0
    end;
get_holiday_buy_num(EId, Role, #holiday{camp_id = CampId, bid = Bid}) ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    list_util:keyfind(EId, Lists, 0).
