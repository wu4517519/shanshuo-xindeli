%%----------------------------------------------------
%% 预言召唤-松果宝藏
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_predict).
-export([
    login/1,
    zero_flush/1,
    init/0,
    push_predict_info/1,
    open/2,
    buy_item/2,
    ref/2,
    buy/2,
    get_free_ref_time/1,
    get_ref_time/2
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_predict.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("holiday.hrl").
-include("game_assets.hrl").

%% 初始化
init() ->
    #m_holiday_predict{}.

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{m_holiday_predict = MHolidayPredict = #m_holiday_predict{camp_id = CampId, info = List}}) ->
    case holiday_lib:get_open_holiday([?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{camp_id = CampId} ->
            AllList = lists:usort(holiday_predict_data:list()),
            {Flag, NRole} = new_login_day(Role),
            NList = login_ref(NRole, AllList, List, Flag, []),
            NRole#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{info = NList}};
        #holiday{camp_id = NewCampId} ->    %% 新一期活动
            AllList = lists:usort(holiday_predict_data:list()),
            {_, NRole} = new_login_day(Role),
            {NList, NRole1} = login_ref(NRole, AllList, List, []),
            NRole1#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{camp_id = NewCampId, info = NList}};
        _ ->
            Role
    end.

%% @doc 零点更新处理
-spec zero_flush(#role{}) -> ok | {ok, #role{}}.
zero_flush(Role = #role{m_holiday_predict = MHolidayPredict = #m_holiday_predict{camp_id = CampId, info = List}}) ->
    Role1 = case holiday_lib:get_open_holiday([?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{camp_id = CampId} ->
            AllList = lists:usort(holiday_predict_data:list()),
            {Flag, NRole} = new_login_day(Role),
            NList = login_ref(NRole, AllList, List, Flag, []),
            NRole#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{info = NList}};
        #holiday{camp_id = NewCampId} ->    %% 新一期活动
            AllList = lists:usort(holiday_predict_data:list()),
            {_, NRole} = new_login_day(Role),
            {NList, NRole1} = login_ref(NRole, AllList, List, []),
            NRole1#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{camp_id = NewCampId, info = NList}};
        _ ->
            Role
    end,
    {ok, Role1}.

%% 是否新一天
new_login_day(Role) ->
    case var:get_var(Role, day, ?var_day_holiday_predict_login, 0) of
        0 ->
            NRole = var:set_var(Role, day, ?var_day_holiday_predict_login, 1),
            {true, NRole};
        _ ->
            {false, Role}
    end.

login_ref(_Role, [], _List, _Flag, L) -> L;
login_ref(Role, [Type|Other], List, Flag, L) ->
    RandList = do_ref(Role, Type),
    case lists:keyfind(Type, #holiday_predict_info.type, List) of
        Data = #holiday_predict_info{rand_lists = RandList1, flag = BuyFlag} ->
            {NewRandList, NewBuyFlag} = case Flag of
                            true ->
                                {RandList, 0};
                            _ ->
                                {RandList1, BuyFlag}
                        end,
            login_ref(Role, Other, List, Flag, [Data#holiday_predict_info{rand_lists = NewRandList, flag = NewBuyFlag} | L]);
        _ ->
            login_ref(Role, Other, List, Flag, [#holiday_predict_info{type = Type, count = 0, buy_list = [], rand_lists = RandList, flag = 0} | L])
    end.

login_ref(NRole, [], _List,  L) -> {L, NRole};
login_ref(Role, [Type|Other], List, L) ->
    RandList = do_ref(Role, Type),
    NRole = set_buy_time(Role, Type, 0),
    case lists:keyfind(Type, #holiday_predict_info.type, List) of
        Data = #holiday_predict_info{} ->
            login_ref(NRole, Other, List, [Data#holiday_predict_info{count = 0, buy_list = [], rand_lists = RandList, flag = 0} | L]);
        _ ->
            login_ref(NRole, Other, List, [#holiday_predict_info{type = Type, count = 0, buy_list = [], rand_lists = RandList, flag = 0} | L])
    end.

%% @doc 松果宝藏全部数据
-spec push_predict_info(#role{}) -> ok | {ok, #role{}}.
push_predict_info(Role = #role{m_holiday_predict = #m_holiday_predict{info = List}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{end_time = EndTime} ->
            Now = date:unixtime(),
            Time = EndTime - Now,
            Ref1 = var:get_var(Role, day, ?var_day_holiday_predict_type_1, 0),
            Ref2 = var:get_var(Role, day, ?var_day_holiday_predict_type_2, 0),
            Buy1 = var:get_var(Role, acc, ?var_holiday_predict_buy_count_1, 0),
            Buy2 = var:get_var(Role, acc, ?var_holiday_predict_buy_count_2, 0),
            IsOpen1 = var:get_var(Role, day, ?var_day_holiday_predict_open_1, 0),
            IsOpen2 = var:get_var(Role, day, ?var_day_holiday_predict_open_2, 0),
            sys_conn:pack_send(16690, {List, Time, Ref1, Ref2, Buy1, Buy2, IsOpen1, IsOpen2});
        _ ->
            sys_conn:pack_send(16690, {[], 0, 0, 0, 0, 0, 0, 0})
    end,
    ok.

%% @doc 打开松果
-spec open(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
open(Role, Type) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{} ->
            case Type of
                ?holiday_predict_type_1 ->
                    {ok, var:set_var(Role, day, ?var_day_holiday_predict_open_1, 1)};
                _ ->
                    {ok, var:set_var(Role, day, ?var_day_holiday_predict_open_2, 1)}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 购买松果币
-spec buy_item(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
buy_item(Role, Num) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{} ->
            ItemId = holiday_predict_data:get_constant(item1),
            Expend = [{Bid, Val*Num} || {Bid, Val} <- holiday_predict_data:get_constant(item_price)],
            Loss = format:val_to_loss(Expend, holiday_predict_buy_item),
            Gain = format:val_to_gain([{ItemId, Num}], holiday_predict_buy_item),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {ok, NRole} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?log_holiday_predict_buy_item, util:fbin(?LS("消耗:~w, 获取:~w"), [Expend, {ItemId, Num}])),
                    {ok, NRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法购买松果币")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 松果刷新
-spec ref(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
ref(Role = #role{m_holiday_predict = MHolidayPredict = #m_holiday_predict{info = List}}, Type) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{bid = Bid} ->
            RefTime = get_ref_time(Role, Type),
            FreeRefime = get_free_ref_time(Type),
            case lists:keyfind(Type, #holiday_predict_info.type, List) of
                Data = #holiday_predict_info{count = Count, buy_list = BuyList} ->
                    case RefTime >= FreeRefime of
                        true ->
                            Expend = cal_refresh_expend(Role),
                            Loss = format:val_to_loss(Expend, holiday_predict_ref),
                            case role_gain:do(Role, Loss) of
                                {ok, NRole} ->
                                    log:log_gain(Loss, Role, NRole, ?log_holiday_predict_ref, util:fbin(?LS("预言召唤-松果宝藏刷新:~w"), [Type])),
                                    RandList = do_ref(NRole, Type),
                                    NewBuyList = [{Id, Count1+1} || {Id, Count1}<- BuyList],  %% 处理购买M次后必不出数据
                                    NewInfo = Data#holiday_predict_info{type = Type, count = Count+1, rand_lists = RandList, buy_list = NewBuyList, flag = 0},
                                    NewList = lists:keyreplace(Type, #holiday_predict_info.type, List, NewInfo),
                                    NewRole = set_ref_time(NRole, Type, RefTime+1),
                                    NewRole1 = NewRole#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{info = NewList}},
                                    holiday:push_bid_can_reward(NewRole1, Bid),
                                    {ok, NewRole1, NewInfo, RefTime+1};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        _ ->
                            RandList = do_ref(Role, Type),
                            NewBuyList = [{Id, Count2+1} || {Id, Count2}<- BuyList],
                            NewInfo = Data#holiday_predict_info{type = Type, count = Count+1, rand_lists = RandList, buy_list = NewBuyList, flag = 0},
                            NewList = lists:keyreplace(Type, #holiday_predict_info.type, List, NewInfo),
                            NewRole = set_ref_time(Role, Type, RefTime+1),
                            NewRole1 = NewRole#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{info = NewList}},
                            holiday:push_bid_can_reward(NewRole1, Bid),
                            {ok, NewRole1, NewInfo, RefTime+1}
                    end;
                _ ->
                    {false, ?T("数据错误")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 计算刷新消耗
cal_refresh_expend(Role) ->
    [{ItemId, ItemNum}] = holiday_predict_data:get_constant(refresh),
    {_, HasNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
    [{_, Val}] = holiday_predict_data:get_constant(item_price),
    case HasNum >= ItemNum of
        true ->
            [{ItemId, ItemNum}];
        _ ->
            Num = (ItemNum - HasNum) * Val,
            [{ItemId, HasNum}, {?assets_gold, Num}]
    end.

%% 刷新松果
do_ref(#role{lev = Lev, m_holiday_predict = #m_holiday_predict{info = List}}, Type) ->
    Num = get_type_num(Type),
    IsMust = case lists:keyfind(Type, #holiday_predict_info.type, List) of
                 #holiday_predict_info{type = Type, count = Count} when Type =:= ?holiday_predict_type_1 ->
                     MustNum = holiday_predict_data:get_constant(must_num_1),
                     case MustNum =:= 0 of
                         false ->
                             (Count+1) rem MustNum =:= 0;
                         _ ->
                             false
                     end;
                 #holiday_predict_info{type = Type, count = Count} ->
                     MustNum = holiday_predict_data:get_constant(must_num_2),
                     case MustNum =:= 0 of
                         false ->
                             (Count+1) rem MustNum =:= 0;
                         _ ->
                             false
                     end;
                 _ ->
                     false
             end,
    BuyList = case lists:keyfind(Type, #holiday_predict_info.type, List) of
                  #holiday_predict_info{buy_list = OldBuyList} ->
                      OldBuyList;
                  _ ->
                      []
              end,
    do_ref(BuyList, Num, Lev, Type, IsMust, []).

do_ref(_BuyList, 0, _Lev, _Type, _IsMust, L) ->
    L;
do_ref(BuyList, Num, Lev, Type, IsMust, L) ->
    RandList = case IsMust of
                   false ->
                       holiday_predict_data:get_rand_list1({Type, Num});
                   _ ->
                       holiday_predict_data:get_rand_list2({Type, Num})
               end,
    Fun = fun({Id, MinLev, MaxLev, Pro, MustNoCount}, Acc) ->
        case Lev >= MinLev andalso Lev < MaxLev of
            true ->
                RefCount = list_util:keyfind(Id, BuyList, 9999),
                case RefCount >= MustNoCount of
                    true ->
                        [{Id, Pro} | Acc];
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    RandList1 = lists:foldl(Fun, [], RandList),
    {Id, _Pro} = util:rand_list(RandList1, 2),
    do_ref(BuyList, Num - 1, Lev, Type, IsMust, [{Num, Id} | L]).

%% @doc 松果购买
-spec buy(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
buy(Role = #role{name = Name, m_holiday_predict = MHolidayPredict = #m_holiday_predict{info = List}}, Type) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3035_func_predict, ?hd_93035_func_predict, ?hd_993035_func_predict]) of
        #holiday{} ->
            BuyTime = get_buy_time(Role, Type),
            LimitBuyTime = get_limit_buy_time(Type),
            case BuyTime >= LimitBuyTime of
                true ->
                    {false, ?T("已达限购次数")};
                _ ->
                    case lists:keyfind(Type, #holiday_predict_info.type, List) of
                        Data = #holiday_predict_info{rand_lists = RandList, buy_list = BuyList, flag = BuyFlag} ->
                            case BuyFlag of
                                0 ->
                                    Expend = cal_buy_expend(Role, Type),
                                    {Award, NoticeList} = get_award(RandList, [], []),
                                    Loss = format:val_to_loss(Expend, holiday_predict_buy_expend),
                                    Gain = format:val_to_gain(Award, holiday_predict_buy_award),
                                    case role_gain:do_notice(Role, Loss ++ Gain) of
                                        {ok, NRole} ->
                                            Str = case Type of
                                                      ?holiday_predict_type_1 ->
                                                          ?log_holiday_predict_buy_expend_1;
                                                      _ ->
                                                          ?log_holiday_predict_buy_expend_2
                                                  end,
                                            log:log_gain(Loss ++ Gain, Role, NRole, Str, util:fbin(?LS("宝藏类型:~w, 消耗:~w, 获取:~w"), [Type, Expend, Award])),
                                            NRole1 = set_buy_time(NRole, Type, BuyTime+1),
                                            do_notice(NRole1#role.id, Name, NoticeList),
                                            NewBuyList = do_limit_item(RandList, BuyList, Type),
                                            NewInfo = Data#holiday_predict_info{buy_list = NewBuyList, flag = 1},
                                            NewList = lists:keyreplace(Type, #holiday_predict_info.type, List, NewInfo),
                                            {ok, NRole1#role{m_holiday_predict = MHolidayPredict#m_holiday_predict{info = NewList}}, BuyTime+1, NewInfo};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg};
                                        _ ->
                                            {false, ?T("无法购买松果")}
                                    end;
                                _ ->
                                    {false, ?T("当前松果物品已购买")}
                            end;
                        _ ->
                            {false, ?T("数据错误")}
                    end
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 传闻处理
do_notice(_Rid, _Name, []) ->
    skip;
do_notice(RoleId = {Rid, SrvId}, Name, [{ItemId, ItemNum}| Rest] ) ->
    Msg = util:format_ex(?T("欧皇附体的预言召唤师！~s 在松果宝藏活动中刷出了~s！快来参与吧！！"), [color:format({name, {Rid, SrvId}, Name}), color:format({item, {ItemId, ItemNum}})]),
    notice:broadcast(rumor, Msg),
    do_notice(RoleId, Name, Rest).

%% 处理购买M次后必不出数据
do_limit_item([], BuyList, _Type) ->
    BuyList;
do_limit_item([{_, Id} | Other], BuyList, Type) ->
    case holiday_predict_data:get_item_must_no_count({Type, Id}) > 0 of
        true ->
            NewBuyList = lists:keystore(Id, 1, BuyList, {Id, 0}),
            do_limit_item(Other, NewBuyList, Type);
        _ ->
            do_limit_item(Other, BuyList, Type)
    end.

get_award([], Award, NoticeList) ->
    {Award, NoticeList};
get_award([{_, Id} | Other], Award, NoticeList) ->
    {ItemId, Num, IsNotice} = holiday_predict_data:get_award_by_id(Id),
    case IsNotice > 0 of
        true ->
            get_award(Other, [{ItemId, Num} | Award], [{ItemId, Num} | NoticeList]);
        _ ->
            get_award(Other, [{ItemId, Num} | Award], NoticeList)
    end.

%% 获取松果数量
get_type_num(?holiday_predict_type_1) ->
    holiday_predict_data:get_constant(num_1);
get_type_num(_) ->
    holiday_predict_data:get_constant(num_2).

get_ref_time(Role, ?holiday_predict_type_1) ->
    var:get_var(Role, day, ?var_day_holiday_predict_type_1, 0);
get_ref_time(Role, _) ->
    var:get_var(Role, day, ?var_day_holiday_predict_type_2, 0).

get_buy_time(Role, ?holiday_predict_type_1) ->
    var:get_var(Role, acc, ?var_holiday_predict_buy_count_1, 0);
get_buy_time(Role, _) ->
    var:get_var(Role, acc, ?var_holiday_predict_buy_count_2, 0).

set_ref_time(Role, ?holiday_predict_type_1, Num) ->
    var:set_var(Role, day, ?var_day_holiday_predict_type_1, Num);
set_ref_time(Role, _, Num) ->
    var:set_var(Role, day, ?var_day_holiday_predict_type_2, Num).

set_buy_time(Role, ?holiday_predict_type_1, Num) ->
    var:set_var(Role, acc, ?var_holiday_predict_buy_count_1, Num);
set_buy_time(Role, _, Num) ->
    var:set_var(Role, acc, ?var_holiday_predict_buy_count_2, Num).

%% 获取免费刷新次数
get_free_ref_time(?holiday_predict_type_1) ->
    holiday_predict_data:get_constant(free_time1);
get_free_ref_time(_) ->
    holiday_predict_data:get_constant(free_time2).

%% 获取限购次数
get_limit_buy_time(?holiday_predict_type_1) ->
    holiday_predict_data:get_constant(buy_time1);
get_limit_buy_time(_) ->
    holiday_predict_data:get_constant(buy_time2).

get_expend(Type, Type1) ->
    {Item, Gold} = holiday_predict_data:get_expend(Type),
    case Type1 of
        ?holiday_predict_buy_type_1 ->
            Item;
        _ ->
            Gold
    end.

%% 计算购买消耗
cal_buy_expend(Role, Type) ->
    [{ItemId, ItemNum}] = get_expend(Type, ?holiday_predict_buy_type_1),
    {_, HasNum} = package:count(by_base_id, ItemId, Role#role.p_bag),
    [{_, Val}] = holiday_predict_data:get_constant(item_price),
    case HasNum >= ItemNum of
        true ->
            [{ItemId, ItemNum}];
        _ ->
            Num = (ItemNum - HasNum) * Val,
            [{ItemId, HasNum}, {?assets_gold, Num}]
    end.