%%----------------------------------------------------
%% 团购
%%
%% @author yzq<741287960@qq.com>
%%----------------------------------------------------
-module(holiday_groupon).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([
    gm/1,
    env_info/1,
    reward_info/2,
    current_discount/2,
    add/1,
    check_status/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_exchange_info/1
    ,take_exchange/3
    ,exchange_clean_buy/1
]).
-record(state, {
            switch = close       %% 开关 open|close
}).
-include("common.hrl").
-include("holiday.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("log.hrl").

%%%%%%%%%%%%%%%%%%%%%% 杂货铺团购处理 %%%%%%%%%%%%%%%%%%
%% 获取杂货铺基本信息
-spec get_exchange_info(#role{}) -> ok.
get_exchange_info(Role = #role{lev = Lev}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3028_exchange, ?hd_93028_exchange, ?hd_993028_exchange]) of
        #holiday{camp_id = CampId} ->
            {AllDayList, AllList} = sys_env:get({?MODULE, CampId}, {[],[]}),
            {DayList, BuyList} = holiday_lib:get_tv_val(CampId, ?hd_93028_exchange, Role),

            Fun = fun(Id, Acc) ->
                case check_limit(Role, holiday_exchange_data:get_limit(Id)) of
                    true ->
                        Val1 = list_util:keyfind(Id, DayList, 0),
                        Val2 = list_util:keyfind(Id, BuyList, 0),
                        Val3 = list_util:keyfind(Id, AllDayList, 0),
                        Val4 = list_util:keyfind(Id, AllList, 0),
                        [{Id, Val1, Val2, Val3, Val4} | Acc];
                    _ ->
                        Acc
                end
            end,
            PushList = lists:foldl(Fun, [], holiday_exchange_data:list()),
            sys_conn:pack_send(16688, {PushList}),
            ok;
        _ ->
            notice:alert(?T("活动已结束")),
            ok
    end.
check_limit(_Role, []) -> true;
check_limit(Role = #role{lev = Lev}, [{lev, MinLev, MaxLev} | Other]) ->
    case Lev >= MinLev andalso Lev =< MaxLev of
        true -> check_limit(Role, Other);
        _ -> {false, ?T("等级不符合购买条件")}
    end.

%% 杂货铺 兑换
-spec take_exchange(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
take_exchange(Role, Id, Num) when Num > 0 ->
    case holiday_lib:get_open_holiday(Role, [?hd_3028_exchange, ?hd_93028_exchange, ?hd_993028_exchange]) of
        Holiday = #holiday{camp_id = CampId, bid = Bid} ->
            case check_limit(Role, holiday_exchange_data:get_limit(Id)) of
                true ->
                    case holiday_exchange_data:get_buy_info(Id) of
                        {Expend, Award} ->
                            case holiday_exchange_data:get_limit_info(Id) of
                                {Limit1, Limit2, Limit3, Limit4} ->
                                    {AllDayList, AllList} = sys_env:get({?MODULE, CampId}, {[],[]}),
                                    {DayList, BuyList} = holiday_lib:get_tv_val(CampId, Bid, Role),

                                    Val1 = list_util:keyfind(Id, DayList, 0),
                                    Val2 = list_util:keyfind(Id, BuyList, 0),
                                    Val3 = list_util:keyfind(Id, AllDayList, 0),
                                    Val4 = list_util:keyfind(Id, AllList, 0),

                                    if
                                        Limit1 > 0, (Val1 + Num) > Limit1-> {false, ?T("今日购买已达上限")};
                                        Limit2 > 0, (Val2 + Num) > Limit2-> {false, ?T("商品购买已达上限")};
                                        Limit3 > 0, (Val3 + Num) > Limit3-> {false, ?T("今日全服购买已达上限")};
                                        Limit4 > 0, (Val4 + Num) > Limit4-> {false, ?T("商品全服购买已达上限")};
                                        true ->
                                            NewExpend = [{ItemIdT, util:round(NumT * Num)} || {ItemIdT, NumT} <- Expend],
                                            NewAward = [{ItemIdT, util:round(NumT * Num)} || {ItemIdT, NumT} <- Award],
                                            Loss = format:val_to_loss(NewExpend, hd_3028_buy),
                                            Gain = format:val_to_gain(NewAward, hd_3028_buy),
                                            case role_gain:do_notice(Role, Loss ++ Gain) of
                                                {ok, NRole} ->
                                                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("运营活动_杂货铺"), util:fbin(?T("兑换id:~w ~w"), [Id, Num])),
                                                    case Limit3 >0 orelse Limit4 > 0 of
                                                        true ->
                                                            info({exchange_add_count, CampId, Id, Num});
                                                        _ -> skip
                                                    end,
                                                    NDayList = util:if_true(Limit1 == 0, DayList, lists:keystore(Id, 1, DayList, {Id, Val1 + Num})),
                                                    NBuyList = util:if_true(Limit2 == 0, BuyList, lists:keystore(Id, 1, BuyList, {Id, Val2 + Num})),
                                                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {NDayList, NBuyList}, ExpireSec),
                                                    get_exchange_info(NewRole),
                                                    {ok, NewRole};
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
                            {false, ?T("没有该奖励")}
                    end;
                _ ->
                    {false, ?T("购买条件不足")}
            end;
        _ ->
            {false, ?T("活动已结束")}
    end;
take_exchange(_, _, _) ->
    {false, ?T("购买数量不对")}.

%% 杂货铺清除天累积购买
-spec exchange_clean_buy(day | all) -> ok.
exchange_clean_buy(Type) ->
    case holiday_lib:get_open_holiday([?hd_3028_exchange, ?hd_93028_exchange, ?hd_993028_exchange]) of
        #holiday{camp_id = CampId} ->
            info({exchange_clean_buy, Type, CampId});
        _ -> ok
    end.

%% GM
gm(Role) ->
    NRole = var:set_var(Role, {timeout, date:unixtime(zero) + ?day_s(2)}, {holiday, 11001}, {0, [{1, 1, [5000,5000,5000]}]}),
    {ok, NRole}.

%% @doc 检查活动状态
check_status() ->
    ?MODULE ! check_status.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call({get_env_info, CampId}, _From, State) ->
    Reply = env_info(CampId),
    {reply, Reply, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({exchange_clean_buy, day, CampId}, State) ->
    {_, AllList} = sys_env:get({?MODULE, CampId}, {[],[]}),
    save(CampId, {[], AllList}),
    {noreply, State};
handle_info({exchange_clean_buy, all, CampId}, State) ->
    save(CampId, {[], []}),
    {noreply, State};
handle_info({exchange_add_count, CampId, Id, BuyCount}, State) ->
    {AllDayList, AllList} = sys_env:get({?MODULE, CampId}, {[],[]}),
    DayCount = list_util:keyfind(Id, AllDayList, 0),
    AllCount = list_util:keyfind(Id, AllList, 0),
    NAllDayList = lists:keystore(Id, 1, AllDayList, {Id, DayCount + BuyCount}),
    NAllList = lists:keystore(Id, 1, AllList, {Id, AllCount + BuyCount}),
    save(CampId, {NAllDayList, NAllList}),
    {noreply, State};
handle_info({add, Id}, State) ->
    case get_open_holiday() of
        #holiday{camp_id = CampId} ->
            List = env_info(CampId),
            InitDiscount = list_util:keyfind(0, holiday_groupon_data:discount({CampId, Id}), 1000),
            InitCount = holiday_groupon_data:get_init({CampId, Id}),
            {_, BuyCount, Discount} = list_util:keyfind(Id, 1, List, {Id, InitCount, InitDiscount}),
            NewBuyCount = BuyCount + 1,
            NewDiscount = case [DiscountT || {Goal, DiscountT} <- holiday_groupon_data:discount({CampId, Id}), NewBuyCount >= Goal] of
                              DT = [_ | _] -> lists:min(DT);
                              _ -> Discount
                          end,
            NewList = lists:keystore(Id, 1, List, {Id, NewBuyCount, NewDiscount}),
            save(CampId, NewList),
            ok;
        _ -> skip
    end,
    {noreply, State};

%% 定时自增一下
handle_info(auto_add, State = #state{switch = open}) ->
    Now = date:unixtime(),
    IsCanAdd = case cluster_group:has_main() of
                true -> cluster_group:is_main();  %% 若存在跨服，则主服才自增
                _ -> true      %% 若不存在跨服，则本服自增
            end,
    case IsCanAdd of
        true ->
            case get_open_holiday() of
                #holiday{camp_id = CampId, end_time = EndTime} when EndTime - Now > ?day_s ->
                    List = env_info(CampId),
                    Ids = holiday_groupon_data:ids(CampId),
                    Fun = fun(Id, Acc) ->
                        MaxCount = holiday_groupon_data:max_count({CampId, Id}),
                        InitDiscount = list_util:keyfind(0, holiday_groupon_data:discount({CampId, Id}), 1000),
                        InitCount = holiday_groupon_data:get_init({CampId, Id}),
                        {_, BuyCount, Discount} = list_util:keyfind(Id, 1, List, {Id, InitCount, InitDiscount}),
                        AutoAddRateList = holiday_groupon_data:get_auto_rate({CampId, Id}),
                        AutoAddRate = calc_auto_rate(AutoAddRateList, BuyCount, MaxCount),
                        NewBuyCount = if
                                          BuyCount =< MaxCount -> BuyCount + util:round(MaxCount * AutoAddRate / 1000);
                                          true -> BuyCount
                                      end,
%%                        NewBuyCount = if
%%                                          BuyCount =< (MaxCount * 0.6) -> BuyCount + util:round(MaxCount * 3 / 100);
%%                                          BuyCount =< (MaxCount * 0.9) -> BuyCount + util:round(MaxCount * 2 / 100);
%%                                          BuyCount =< MaxCount -> BuyCount + util:round(MaxCount * 1 / 100);
%%                                          true -> BuyCount
%%                                      end,
                        NewDiscount = case [DiscountT || {Goal, DiscountT} <- holiday_groupon_data:discount({CampId, Id}), NewBuyCount >= Goal] of
                                          DT = [_ | _] -> lists:min(DT);
                                          _ -> Discount
                                      end,
                        lists:keystore(Id, 1, Acc, {Id, NewBuyCount, NewDiscount})
                          end,
                    NewList = lists:foldl(Fun, List, Ids),
                    save(CampId, NewList),
                    util:set_timer(auto_add_timer, ?minu_s(15), auto_add),
                    ?INFO("团购自增前【~w】 自增后【~w】", [List, NewList]),
                    ok;
                _ ->
                    skip
            end;
        _ ->
            skip
    end,
    {noreply, State};

%% 检查活动状态
handle_info(check_status, State = #state{switch = Switch}) ->
    NState =
        case get_open_holiday() of
            #holiday{} ->
                case Switch of
                    close ->
                        ?INFO("检查团购活动状态:~w to open", [Switch]),
                        util:set_timer(save_env_timer, ?minu_s(30), save_env),
                        util:set_timer(auto_add_timer, ?minu_s(15), auto_add),
                        State#state{switch = open};
                    open ->
                        ?INFO("检查团购活动状态:~w", [Switch]),
                        util:set_timer(save_env_timer, ?minu_s(30), save_env),
                        util:set_timer(auto_add_timer, ?minu_s(15), auto_add),
                        State
                end;
            _ ->
                case Switch of
                    open ->
                        ?INFO("检查团购活动状态:~w to close", [Switch]),
                        State#state{switch = close};
                    close ->
                        ?INFO("检查团购活动状态:~w", [Switch]),
                        State
                end
        end,
    {noreply, NState};

%% 加入开启了跨服，这尝试把数据同步到主服去
handle_info(cluster_open, State) ->
    case cluster_group:has_main() of
        true ->
            case cluster_group:is_main() of
                false ->
                    case get_open_holiday() of
                        #holiday{camp_id = CampId} ->
                            EnvInfo = env_info(CampId),
                            ?INFO("【~w】团购活动开启团购，同步数据到主服【~w】", [CampId, EnvInfo]),
                            cluster_group:cast_main(holiday_groupon, info, [{sync_main_cluster_info, CampId, EnvInfo}]),
                            save(CampId, []),
                            {noreply, State};
                        _ ->
                            {noreply, State}
                    end;
                _ -> %% 是主服，
                    {noreply, State}
            end;
        _ ->  %% 未连上主服，等待主服通信
            {noreply, State}
    end;

%% 主服接收到了别的服的团购信息，尝试同步
handle_info({sync_main_cluster_info, CampId, OtherInfo}, State)->
    ?INFO("~w团购数据同步到主服~w",[CampId, OtherInfo]),
    case cluster_group:is_main() of
        true ->
            case get_open_holiday() of
                #holiday{camp_id = CampId} -> %% 开启的是同一个活动
                    EnvInfo = env_info(CampId),
                    Fun = fun({Id, BuyCount, Discount}, Acc) ->
                                case lists:keyfind(Id, 1, Acc) of
                                    {_, OldBuyCount, _} ->
                                        NewBuyCount = OldBuyCount + BuyCount,
                                        NewDiscount = case [DiscountT || {Goal, DiscountT} <- holiday_groupon_data:discount({CampId, Id}), NewBuyCount >= Goal] of
                                                          DT = [_ | _] -> lists:min(DT);
                                                          _ -> Discount
                                                      end,
                                        lists:keystore(Id, 1, Acc, {Id, NewBuyCount, NewDiscount});
                                    _ ->
                                        lists:keystore(Id, 1, Acc, {Id, BuyCount, Discount})
                                end
                           end,
                    NewEnvInfo = lists:foldl(Fun, EnvInfo, OtherInfo),
                    ?INFO("主服同步团购数据，原数据【~w】，新数据【~w】", [EnvInfo, NewEnvInfo]),
                    save(CampId, NewEnvInfo),
                    {noreply, State};
                #holiday{} ->  %% 开启了活动，却不是同一个活动
                    ?ERR("开启了团购活动，却不是同一个活动"),
                    {noreply, State};
                _ ->
                    {noreply, State}
            end;
        _ ->
            {noreply, State}
    end;

%% 定时保存一下团购数据
handle_info(save_env, State = #state{switch = open}) ->
    case get_open_holiday() of
        #holiday{camp_id = CampId} ->
            EnvInfo = env_info(CampId),
            ?INFO("当前的团购信息 ~w", [EnvInfo]),
            util:set_timer(save_env_timer, ?minu_s(30), save_env),
            ok;
        _ ->
            ?ERR("团购未开启却尝试保存信息，理论上不会进来"),
            skip
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 奖励信息
reward_info(#holiday{camp_id = CampId, bid = Bid}, Role) ->
    {_, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    List = cluster_env_info(CampId),
    RewardList = holiday_groupon_data:reward_list(CampId),
    Fun = fun({Aim, Items, OldPrice, Limit, AllLimit}, {AccRebate, Acc}) ->
                InitDiscount = list_util:keyfind(0, holiday_groupon_data:discount({CampId, Aim}), 1000),
                InitCount = holiday_groupon_data:get_init({CampId, Aim}),
                {_, BuyCount, Discount} = list_util:keyfind(Aim, 1, List, {Aim, InitCount, InitDiscount}),
                Price = util:round(OldPrice * (Discount / 1000)),
                NewLimit = util:if_true(Limit =/= 0, Limit, AllLimit),
                {AimStatus, Rebate, LimitArgs} =
                    case lists:keyfind(Aim, 1, GetAimList) of
                        {Aim, Count, BuyPriceL} ->   %% 兼容老版本只有日限购的情况,因为有可能有的号还没进行0点返利操作
                            RebateT = lists:sum([max(0, BuyPrice - Price)  ||  BuyPrice <- BuyPriceL]),
                            {util:if_true(Limit >= Count, ?holiday_status_after, ?holiday_status_not), RebateT, [{?holiday_ext_count, Count, <<>>}, {?holiday_ext_rebate_gold, RebateT, <<>>}]};
                        {Aim, DayCount, AllCount, BuyPriceL} ->
                            NewCount = util:if_true(Limit =/= 0, DayCount, AllCount),
                            RebateT = lists:sum([max(0, BuyPrice - Price)  ||  BuyPrice <- BuyPriceL]),
                            {util:if_true(NewLimit >= NewCount, ?holiday_status_after, ?holiday_status_not), RebateT, [{?holiday_ext_count, NewCount, <<>>}, {?holiday_ext_rebate_gold, RebateT, <<>>}]};
                        _ ->
                            {?holiday_status_not, 0, [{?holiday_ext_count, 0, <<>>}, {?holiday_ext_rebate_gold, 0, <<>>}]}
                    end,
                AimExt = [{?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}, {?holiday_ext_limit_num, NewLimit, <<>>}, {?holiday_ext_acc_count, BuyCount, <<>>}],
                ItemValList = format:item_to_val(Items),
                Data = {Aim, ?l2b(?T("")), AimStatus, ItemValList, AimExt ++ LimitArgs},
                {AccRebate+Rebate, [Data | Acc]};
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w][CampId:~w]配置有误:~w", [Role#role.name, Bid, CampId, Unknow]),
            Acc
        end,
    {AccRebate, AimList} = lists:foldl(Fun, {0, []}, RewardList),
    {AccRebate, AimList}.

%% 现时折扣
current_discount(CampId, Id) ->
    case cluster_env_info(CampId) of
        List when is_list(List) ->
            InitDiscount = list_util:keyfind(0, holiday_groupon_data:discount({CampId, Id}), 1000),
            InitCount = holiday_groupon_data:get_init({CampId, Id}),
            {_, _, Discount} = list_util:keyfind(Id, 1, List, {Id, InitCount, InitDiscount}),
            Discount;
        _ ->
            false
    end.


%% 当前活动信息  {物品ID，已出售数量，当前折扣}
env_info(CampId) ->
    sys_env:get({?MODULE, CampId}, []).

%% @doc 保存当前信息
save(CampId, Val) ->
    sys_env:save({?MODULE, CampId}, Val).

%% @doc 获取活动数据
get_open_holiday() ->
    Bids = [?hd_3009_func_groupon, ?hd_93009_func_groupon, ?hd_993009_func_groupon],
    holiday_lib:get_open_holiday(Bids).

%% 判断开启类型
cluster_env_info(CampId) ->
    case sys_env:get(group_id) of
        0 ->
            env_info(CampId);
        _ ->
            case cluster_group:has_main() of
                true ->
                    case cluster_group:call_main(holiday_groupon, call, [{get_env_info, CampId}]) of
                        L when is_list(L)-> L;
                        _ ->
                            ?ERR("无法跨服获取团购数据"),
                            false
                    end;
                _ ->
                    env_info(CampId)
            end
    end.

add(Id) ->
    case sys_env:get(group_id) of
        0 ->
            info({add, Id});
        _ ->
            case cluster_group:has_main() of
                true ->
                    cluster_group:cast_main(holiday_groupon, info, [{add, Id}]);
                _ ->
                    info({add, Id})
            end
    end.

%% 计算增加的比率(千分比)
calc_auto_rate([], _, _) -> 1000;
calc_auto_rate([{MinCountRate, MaxCountRate, AutoAddRate} | Other], BuyCount, MaxCount) ->
    if
        BuyCount >= MaxCount * MinCountRate / 1000 andalso BuyCount =< MaxCount * MaxCountRate / 1000 ->
            AutoAddRate;
        true -> calc_auto_rate(Other, BuyCount, MaxCount)
    end.