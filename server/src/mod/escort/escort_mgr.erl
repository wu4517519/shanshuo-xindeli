%%----------------------------------------------------
%% 护送管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(escort_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_escort/1
    ,match2/2
    ,cluster_check_can_combat/2
    ,check_can_combat/2
    ,cluster_match/3
    ,cluster_match2/4
]).
-record(state, {}).
-include("common.hrl").
-include("escort.hrl").
-include("activity.hrl").
-include("role.hrl").
-include("cluster.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 获取指定护送信息
-spec get_escort(role_id()) -> #escort{} | false.
get_escort(RoleId = {_, SId}) ->
    case cluster_lib:call(SId, ets, lookup, [escort_data, RoleId]) of
%%    case ets:lookup(escort_data, RoleId) of
        [Data = #escort{} | _] -> Data;
        _ -> false
    end.

%% @doc 获取指定护送信息
-spec match2(list(), role_id()) -> list().
match2(ExcludeRoleIds, RoleId) ->
    Now = date:unixtime(),
    PlunderLimit = ?escort_max_mon_plunder_limit,
    L = case ets:select(escort_data,
        ets:fun2ms(fun(E = #escort{end_time = EndTime, plunder_lists = Plunders}) when EndTime > Now andalso length(Plunders) < PlunderLimit  -> E end),
        length(ExcludeRoleIds) + 20
    ) of
        {T, _} -> T;
        _ -> []
    end,
    L2 = [Data || Data =  #escort{id = Id, plunder_lists = Temp} <- L, lists:member(RoleId, Temp) == false andalso lists:member(Id, ExcludeRoleIds) == false],
    case L2 of
        [F | _] -> [F];
        _ -> []
    end.

%% @doc 跨服获取指定护送信息
-spec cluster_match(role_id(), role_id(), pos_integer()) -> list().
cluster_match(RoleId, MustId, Power) ->
    List1 = ets:lookup(escort_data, MustId),
    PlunderLimit = ?escort_max_mon_plunder_limit,
    PlunderNum = ?escort_max_plunder_num,
    LimitPower = trunc(Power * escort_data:const(power_range) * 0.001),
    Now = date:unixtime(),
    Spec = ets:fun2ms(fun(E = #escort{id = RId, end_time = EndTime, plunder_lists = Plunders, power = PowerT})
        when RId =/= RoleId
        andalso RId =/= MustId
        andalso EndTime > Now
        andalso abs(Power - PowerT) >= LimitPower
        andalso length(Plunders) < PlunderLimit
        -> E
    end),
    OtherServerList = case cluster_group:get_group() of
        {true, #cross_group{group_list = L}} -> [NodeT || #srv{node = NodeT} <- L];
        _ -> []
    end,
%%    ServerNum = util:if_true(length(OtherServerList) == 0, 3, util:floor(PlunderNum/(length(OtherServerList)))),
    ServerNum = 8,
    ClusterLists = do_cluster_match(OtherServerList, List1, RoleId, MustId, Spec, ServerNum),
    ClusterNum = length(ClusterLists),
    case ClusterNum >= PlunderNum of
        true ->
            list_util:rand_more(ClusterLists, PlunderNum);
        _ ->
            Spec2 = ets:fun2ms(fun(E = #escort{id = RId, end_time = EndTime, plunder_lists = Plunders})
                when RId =/= RoleId
                andalso RId =/= MustId
                andalso EndTime > Now
                andalso length(Plunders) < PlunderLimit
                -> E
            end),
            L3 = case ets:select(escort_data, Spec2, PlunderNum * 2) of
                    {T, _} -> T;
                    _ -> []
                end,
            L2 = [ETemp || ETemp = #escort{id = RIdT} <- L3, lists:keyfind(RIdT, #escort.id, ClusterLists) == false],
            L2 ++ ClusterLists
    end.

do_cluster_match([], L, _RoleId, _MustId, _Spec, _ServerNum) -> L;
do_cluster_match([MainNode | Other], L, RoleId, MustId, Spec, ServerNum) ->
    case cluster_lib:call({node, MainNode}, escort_mgr, cluster_match2, [RoleId, MustId, Spec, ServerNum]) of
        ListT when is_list(ListT) -> do_cluster_match(Other, L ++ ListT, RoleId, MustId, Spec, ServerNum);
        _ -> do_cluster_match(Other, L, RoleId, MustId, Spec, ServerNum)
    end.

%% @doc 获取指定护送信息
-spec cluster_match2(role_id(), role_id(), fun(), pos_integer()) -> list().
cluster_match2(RoleId, MustId, Spec, ServerNum) ->
    List1 = ets:lookup(escort_data, MustId),
    L = case ets:select(escort_data, Spec, ServerNum * 2) of
            {T, _} -> T;
            _ -> []
        end,
    L2 = [Data || Data =  #escort{plunder_lists = Temp} <- L, lists:member(RoleId, Temp) == false],
    {L3, _} = list_util:split(ServerNum - length(List1), L2),
    L3 ++ List1.

%%%% @doc 获取指定护送信息
%%-spec match(role_id(), role_id()) -> list().
%%match(RoleId, MustId) ->
%%    Now = date:unixtime(),
%%    List1 = ets:lookup(escort_data, MustId),
%%    PlunderLimit = ?escort_max_mon_plunder_limit,
%%    PlunderNum = ?escort_max_plunder_num,
%%    Spec = ets:fun2ms(fun(E = #escort{id = RId, end_time = EndTime, plunder_lists = Plunders})
%%        when RId =/= RoleId
%%        andalso RId =/= MustId
%%        andalso EndTime > Now
%%        andalso length(Plunders) < PlunderLimit
%%        -> E
%%    end),
%%    L = case ets:select(escort_data, Spec, PlunderNum * 2) of
%%            {T, _} -> T;
%%            _ -> []
%%        end,
%%    L2 = [Data || Data =  #escort{plunder_lists = Temp} <- L, lists:member(RoleId, Temp) == false],
%%    {L3, _} = list_util:split(PlunderNum - length(List1), L2),
%%    L3 ++ List1.

%% @doc 判断跨服订单能否掠夺
-spec cluster_check_can_combat(role_id(), role_id()) -> {false, binary()} | ok.
cluster_check_can_combat(Id, TarRoleId = {_, SId}) ->
    case catch cluster_lib:call(SId, escort_mgr, check_can_combat, [Id, TarRoleId]) of
        {false, Msg} ->
            {false, Msg};
        {ok, Quality} -> {ok, Quality};
        _ -> {false, ?T("请求超时")}
    end.

%% @doc 判断能否掠夺
-spec check_can_combat(role_id(), role_id()) -> {false, binary()} | ok.
check_can_combat(Id, TarRoleId) ->
    case catch call({check_can_combat, Id, TarRoleId}) of
        {false, Msg} ->
            {false, Msg};
        {ok, Quality} -> {ok, Quality};
        _ -> {false, ?T("请求超时")}
    end.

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
    %% 护送订单管理
    dets:open_file(escort_data, [{file, "./dets/escort_data.dets"}, {keypos, #escort.id}]),
    ets:new(escort_data, [set, named_table, public, {keypos, #escort.id}]),
    Fun = fun(E, Acc) ->
        case E of
            #escort{} ->
                [E#escort{combat_lists = []} | Acc];
            {escort, Id, Name, Gid, Quality, EndTime, PlunderLists, _CombatLists} ->
                GName = case role_robot:get_role(Id) of
                            #role_robot{gname = GNameT} -> GNameT;
                            _ -> <<>>
                        end,
                NE = #escort{
                    id = Id,
                    name = Name,
                    gid = Gid,
                    gname = GName,
                    quality = Quality,
                    end_time = EndTime,
                    plunder_lists = PlunderLists,
                    combat_lists = []
                },
                [NE | Acc];
            {escort, Id, Name, Gid, Quality, EndTime, PlunderLists, _CombatLists, GName} ->
                Power = case role_robot:get_role(Id) of
                            #role_robot{power = PowerT} -> PowerT;
                            _ -> 0
                        end,
                NE = #escort{
                    id = Id,
                    name = Name,
                    gid = Gid,
                    gname = GName,
                    quality = Quality,
                    end_time = EndTime,
                    plunder_lists = PlunderLists,
                    combat_lists = [],
                    power = Power
                },
                [NE | Acc]
        end

    end,
    List = dets:foldl(Fun, [], escort_data),
    ets:insert(escort_data, List),
    %% self() ! double_time,
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call({check_can_combat, Id, TarRoleId}, _From, State) ->
    Replay = case get_escort(TarRoleId) of
        E = #escort{quality = Quality, plunder_lists = List, combat_lists = CombatList} ->
            Flag = lists:member(Id, List ++ CombatList),
            Num1 = length(List),
            Num2 = (length(List) + length(CombatList)),
            MaxCount = ?escort_max_mon_plunder_limit,
            if
                Num1 >= MaxCount ->
                    {false, ?T("该玩家被掠夺次数已达上限")};
                Num2 >= MaxCount ->
                    {false, ?T("目前其他玩家正在争夺该雇佣兽的寻宝奖励，暂时不能掠夺")};
                Flag == true ->
                    {false, ?T("已掠夺过该雇佣兽，不可再掠夺它哦！")};
                true ->
                    NewE = E#escort{combat_lists = [Id | CombatList]},
                    ets:insert(escort_data, NewE),
                    {ok, Quality}
            end;
        _ ->
            {false, ?T("该雇佣兽已过期")}
    end,
    {reply, Replay, State};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(double_time, State) ->
    case get_double_time() of
        {StartTime, EndTime, TimeRef} ->
            role_group:apply(world, {escort, push_is_double, []}),
            activity_global:set_and_push(?activity_escort_double, ?activity_status_start, [date:unixtime() + TimeRef]),
            put(escort_double_time, erlang:send_after(TimeRef * 1000, self(), double_time)),
            Msg = color:msg(?T("~ts的双倍奖励时间已经开始（~ts-~ts），请冒险者们抓紧时间！~ts"), [{string, {blue, ?T("“萌兽夺宝”")}}, {time, {green, StartTime}}, {time, {green, EndTime}}, {href, {?click_type_escort_double, green, [], ?T("【我要夺宝】")}}]),
            notice:broadcast(rumor, Msg);
        _ ->
            activity_global:set_and_push(?activity_escort_double, ?activity_status_end, [0]),
            put(escort_double_time, erlang:send_after(gte_double_end_time(), self(), double_time)),
            ok
    end,
    {noreply, State};

handle_info({delete, RoleId}, State) ->
    ets:delete(escort_data, RoleId),
    dets:delete(escort_data, RoleId),
    role_group:apply(world, {escort, time_check, [RoleId]}),
    {noreply, State};

handle_info({del_combat_role, RoleId, TarRoleId}, State) ->
    case get_escort(TarRoleId) of
        E = #escort{combat_lists = L} ->
            NewE = E#escort{combat_lists = lists:delete(RoleId, L)},
            ets:insert(escort_data, NewE);
        _ ->
            ok
    end,
    {noreply, State};

handle_info({combat_win, Id, TarRoleId, RolePid}, State) ->
    case get_escort(TarRoleId) of
        E = #escort{plunder_lists = List, combat_lists = L} ->
            NewE = E#escort{plunder_lists = [Id | List], combat_lists = lists:delete(Id, L)},
            ets:insert(escort_data, NewE),
            dets:insert(escort_data, NewE),
            role:apply(async, RolePid, {escort, base_info, []});
        _ ->
            ok
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

gte_double_end_time() ->
    TimeList = escort_data:const(double_time),
    Times = [Start || {Start, _}<- TimeList],
    Time = date:next_diff(Times),
    Time * 1000.

get_double_time() ->
    Now = date:unixtime(),
    Times = escort_data:const(double_time),
    get_double_time(Times, Now).
get_double_time([], _Now) ->
    false;
get_double_time([{StartTime, EndTime} | Other], Now) ->
    Time1 = date:next_diff(StartTime),
    Time2 = date:next_diff(EndTime),
    case Time2 >= Time1 of
        true ->
            get_double_time(Other, Now);
        _ ->
            {StartTime, EndTime, Time2}
    end.
