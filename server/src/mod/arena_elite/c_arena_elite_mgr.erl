%%----------------------------------------------------
%% 精英赛中央服管理进程(处理赛季变化)
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_arena_elite_mgr).
-behaviour(gen_fsm).
-export([
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,start_link/0
    ,tab/1
    ,clean/0
    ,add_robot/0
    ,do_ver/1
    ,update_match_power/0
    ,delete_zero_power/0
    ,update_zone_id/0
]).
-export([
    gm_clean_data/0
    ,gm_clean_data/1
]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, first_routine/2, second_routine/2, second_king/2]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = open
          ,period = 1
         }).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").
-include("honor.hrl").

-define(ARENA_ELITE_DETS_NUM, 20).

%% @doc 清除等级未达到开启条件的数据
gm_clean_data() ->
    gm_clean_data(?ARENA_ELITE_DETS_NUM).
gm_clean_data(0) -> ok;
gm_clean_data(N) ->
    TabName = tab(N),
    LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
    Fun = fun(Data = #c_e_role{lev = Lev, zid = Zid}, Acc) ->
        case Lev >= LimitLev of
            false -> Acc;
            _ ->
                case is_integer(Zid) of
                    true -> [Data | Acc];
                    _ -> [Data#c_e_role{zid = 1} | Acc]
                end
        end
    end,
    List = ets:foldl(Fun, [], TabName),
    update_ets(TabName, List, reset_all),
    gm_clean_data(N - 1).

%% @doc GM指令
update_zone_id() ->
    do_update_zone_id(?ARENA_ELITE_DETS_NUM).

%% @doc GM指令
clean() ->
    gen_fsm:send_event(?MODULE, do_clear).

%% @doc 重新计算匹配战力
update_match_power() ->
    info(update_match_power).

%% @doc 删除0战力数据
delete_zero_power() ->
    info(delete_zero_power).

%% @doc GM指令
add_robot() ->
    info(sync_status_to_zone_update_robot).

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout).

%% 更新ets/dets信息
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).

%% @doc INFO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc cast异步请求
cast(Event) ->
    gen_fsm:send_all_state_event(?MODULE, Event).

%% @doc call同步请求
call(Event) ->
    ?GFCALL(?MODULE, Event).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),

    %% 精英赛数据信息
    open_ets(?ARENA_ELITE_DETS_NUM),

    %% 精英赛当前赛季排行榜
    dets:open_file(c_arena_elite_rank, [{file, "./dets/c_arena_elite_rank.dets"}, {keypos, #arena_elite_rank.rank}, {type, set}]),
    ets:new(c_arena_elite_rank, [set, named_table, public, {keypos, #arena_elite_rank.rank}]),
    %% 精英赛历史赛季排行榜
    dets:open_file(c_arena_old_elite_rank, [{file, "./dets/c_arena_old_elite_rank.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_arena_old_elite_rank, [set, named_table, public, {keypos, 1}]),

    %% 精英赛日志数据
    dets:open_file(c_arena_elite_log, [{file, "./dets/c_arena_elite_log.dets"}, {keypos, #arena_elite_log.id}, {type, set}]),
    ets:new(c_arena_elite_log, [set, named_table, public, {keypos, #arena_elite_log.id}]),

    %% 精英赛录像大厅日志数据
    dets:open_file(c_arena_elite_log_hall, [{file, "./dets/c_arena_elite_log_hall.dets"}, {keypos, #arena_elite_log.id}, {type, set}]),
    ets:new(c_arena_elite_log_hall, [set, named_table, public, {keypos, #arena_elite_log.id}]),

    %% 新增ets/dets 处理分战区后排行榜/录像馆/大神风采
    %% 精英赛当前赛季排行榜(以zone_id为主键的排行榜  排行榜数据设定为500)
    dets:open_file(c_arena_elite_rank2, [{file, "./dets/c_arena_elite_rank2.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_arena_elite_rank2, [set, named_table, public, {keypos, 1}]),

    %% 精英赛大神风采日志数据(以zone_id为主键的排行榜  数据设定为100)
    dets:open_file(c_arena_elite_log2, [{file, "./dets/c_arena_elite_log2.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_arena_elite_log2, [set, named_table, public, {keypos, 1}]),

    %% 精英赛录像大厅日志数据（以zone_id为主键）
    dets:open_file(c_arena_elite_log_hall2, [{file, "./dets/c_arena_elite_log_hall2.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_arena_elite_log_hall2, [set, named_table, public, {keypos, 1}]),

    %% 精英赛杂项数据
    dets:open_file(c_arena_elite_other, [{file, "./dets/c_arena_elite_other.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_arena_elite_other, [set, named_table, public, {keypos, 1}]),

    %% 精英赛游戏服上传的数据
    dets:open_file(c_arena_elite_zone_srv_info, [{file, "./dets/c_arena_elite_zone_srv_info.dets"}, {keypos, #c_elite_srv_info.sid}, {type, set}]),
    ets:new(c_arena_elite_zone_srv_info, [set, named_table, public, {keypos, #c_elite_srv_info.sid}]),
    %% 精英赛中央服战区信息{sid, zone_id}
    dets:open_file(c_arena_elite_zone_info, [{file, "./dets/c_arena_elite_zone_info.dets"}, {keypos, 1}, {type, set}]),
    ets:new(c_arena_elite_zone_info, [set, named_table, public, {keypos, 1}]),

    Fun =
        fun(Data) ->
            NewData = arena_elite_ver:do_rank_ver(Data),
            ets:insert(c_arena_elite_rank, NewData),
            dets:insert(c_arena_elite_rank, NewData),
            continue
    end,
    dets:traverse(c_arena_elite_rank, Fun),

%%    ets:from_dets(c_arena_elite_rank, c_arena_elite_rank),
    ets:from_dets(c_arena_old_elite_rank, c_arena_old_elite_rank),
    ets:from_dets(c_arena_elite_log, c_arena_elite_log),
    ets:from_dets(c_arena_elite_log_hall, c_arena_elite_log_hall),

    Fun2 =
        fun(Data = {ZoneId, Lists}) ->
            NewList = [arena_elite_ver:do_rank_ver(DataT) || DataT <- Lists],
            ets:insert(c_arena_elite_rank2, {ZoneId, NewList}),
            dets:insert(c_arena_elite_rank2, {ZoneId, NewList}),
            continue
        end,
    dets:traverse(c_arena_elite_rank2, Fun2),
    %%    ets:from_dets(c_arena_elite_rank2, c_arena_elite_rank2),
    d_ets_lib:load_dets_to_ets(c_arena_elite_log2, c_arena_elite_log2, fun(Data) ->
                {ok, arena_elite_ver:do_log_ver(Data)} 
        end),

%%    Fun =
%%        fun(Data) ->
%%            NewData = arena_elite_ver:do_log_ver(Data),
%%            ets:insert(c_arena_elite_log_hall2, NewData),
%%            dets:insert(c_arena_elite_log_hall2, NewData),
%%            continue
%%        end,
%%    dets:traverse(c_arena_elite_log_hall2, Fun),
    d_ets_lib:load_dets_to_ets(c_arena_elite_log_hall2, c_arena_elite_log_hall2, fun(Data) ->
                {ok, arena_elite_ver:do_log_ver(Data)} 
        end),

    ets:from_dets(c_arena_elite_other, c_arena_elite_other),
    ets:from_dets(c_arena_elite_zone_srv_info, c_arena_elite_zone_srv_info),
    ets:from_dets(c_arena_elite_zone_info, c_arena_elite_zone_info),

    RankL = ets:tab2list(c_arena_elite_rank),
    put(arena_elite_rank, RankL),

    LogList = ets:tab2list(c_arena_elite_log),
    put(c_arena_elite_log, LogList),
    LogList2 = ets:tab2list(c_arena_elite_log_hall),
    put(c_arena_elite_log_hall, LogList2),

    Ms = date:unixtime(ms),
    {Ts, TimeOut, NewPeriod, Switch} =
    case sys_env:get(c_arena_elite_state) of
        {TsT, TimeOutT, NewPeriodT, StateT} ->
            {TsT, TimeOutT, NewPeriodT, StateT};
        _ ->
%%            TimeOutT = date:week_next_diff([1], {0, 0, 0}),
            TimeOutT = date:now_diff(21, {1, 0, 0}),
            {Ms, TimeOutT * 1000, 1, idle}
    end,
    sys_env:save(c_arena_elite_state, {Ts, TimeOut, NewPeriod, Switch}),
    State = #state{ts = Ts, timeout = TimeOut, switch = Switch, period = NewPeriod},
    ?INFO("启动完成"),
    {ok, Switch, State, max(1, Ts + TimeOut - Ms)}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%%%% 游戏服上报参与人数
%%handle_info({update_join_role, {Sid, Num, WorldLev}}, StateName, State) ->
%%    List = c_arena_elite_lib:get_join_num(),
%%    NewLists = lists:keystore(Sid, 1, List, {Sid, Num, WorldLev}),
%%    update_ets(c_arena_elite_other, {arena_elite_join_info, NewLists}, all),
%%    case c_arena_elite_lib:get_srv_zone_id(Sid) of
%%        no_zone ->
%%            NewZonId = c_arena_elite_lib:calc_new_srv_zone({Sid, Num, WorldLev}),
%%            big_world_lib:cast({big_world, Sid}, arena_elite_mgr, info, [{update_zone_id, NewZonId}]);
%%        _ -> skip
%%    end,
%%    continue(StateName, State);
%% 游戏服上报参与人数
handle_info({update_join_role, {Sid, Num, WorldLev, OpenTime, MergeList}}, StateName, State = #state{period = Period}) ->
    Info = #c_elite_srv_info{sid = Sid, num = Num, world_lev = WorldLev, open_time = OpenTime, merge_srvs = MergeList},
    update_ets(c_arena_elite_zone_srv_info, Info, all),
    case c_arena_elite_lib:get_srv_zone_id(Sid) of
        ZoneId when is_integer(ZoneId) ->
            skip;
%%        _ when Period == 1 -> skip;
        _ ->
            {NewZonId, Flag} = c_arena_elite_lib:calc_new_srv_zone(Info),
            case Flag of
                true ->
                    L = c_arena_elite_lib:get_period_zone_info(),
                    c_arena_elite_lib:update_period_zone_info({Period, NewZonId}),
                    NewL = lists:keystore(Period, 1, L, {Period, NewZonId}),
                    big_world_lib:cast({big_world, Sid}, arena_elite_mgr, info, [{update_max_zone_info, NewL}]),
                    big_world_lib:cast(all, arena_elite_mgr, info, [{update_max_zone_id, Period, NewZonId}]);
                _ -> skip
            end,
            big_world_lib:cast({big_world, Sid}, arena_elite_mgr, info, [{update_zone_id, Period, NewZonId, NewZonId}])
    end,
    continue(StateName, State);

%% 游戏服请求获取精英赛战区
handle_info({update_join_role, Sid, FromPid}, StateName, State = #state{period = Period}) ->
    ?DEBUG("===精英赛同步战区~w", [Sid]),
    case c_arena_elite_lib:get_srv_zone_id(Sid) of
        ZoneId when is_integer(ZoneId) ->
            List = c_arena_elite_lib:get_zone_info(),
            MaxZoneId = lists:max([ZonIdT || {ZonIdT, _Num, _SrvInfos}<- List]),
            FromPid ! {update_zone_id, Period, ZoneId, MaxZoneId};
        _ -> ok
    end,
    continue(StateName, State);

%% 增加日志
handle_info({add_log, LogData = #arena_elite_log{atk_id = {_, Sid}}}, StateName, State = #state{period = Period}) ->
    ZondId = c_arena_elite_lib:get_srv_zone_id(Sid),
%%    Logs = case Period == 1 of
%%        true -> util:get(c_arena_elite_log, []);
%%        _ ->
%%            c_arena_elite_lib:get_zone_log(ZondId)
%%    end,
    Logs = c_arena_elite_lib:get_zone_log(ZondId),

    LogId = case Logs of
                [#arena_elite_log{id = LogId1} | _] when LogId1 < 100 -> LogId1 + 1;
                _ -> 1
            end,
    NewLogData = LogData#arena_elite_log{id = LogId},
    {NewLogs, DelLogs} = list_util:split(100, [NewLogData | Logs]),
    [[big_world_lib:cast({big_world, Sid2}, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_replay_info{id = Temp}} <- ReplayList] || #arena_elite_log{atk_id = {_, Sid2}, replay_list = ReplayList} <- DelLogs],
%%    case Period == 1 of
%%        true ->
%%            update_ets(c_arena_elite_log, NewLogs, reset_all),
%%            put(c_arena_elite_log, NewLogs);
%%        _ ->
%%            update_ets(c_arena_elite_log2, {ZondId, NewLogs}, all)
%%    end,
    update_ets(c_arena_elite_log2, {ZondId, NewLogs}, ets),

    continue(StateName, State);
%% 增加录像馆日志
handle_info({add_log_hall, LogData = #arena_elite_log{atk_id = {_, Sid}}}, StateName, State = #state{period = Period}) ->
    ZondId = c_arena_elite_lib:get_srv_zone_id(Sid),
%%    Logs = case Period == 1 of
%%        true -> util:get(c_arena_elite_log_hall, []);
%%        _ ->
%%            c_arena_elite_lib:get_zone_hall_log(ZondId)
%%    end,
    Logs = c_arena_elite_lib:get_zone_hall_log(ZondId),

    LogId = case Logs of
                [#arena_elite_log{id = LogId1} | _] when LogId1 < 2000 -> LogId1 + 1;
                _ -> 1
            end,
    NewLogData = LogData#arena_elite_log{id = LogId},
    {NewLogs, DelLogs} = list_util:split(2000, [NewLogData | Logs]),
    [[big_world_lib:cast({big_world, Sid2}, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_replay_info{id = Temp}} <- ReplayList] || #arena_elite_log{atk_id = {_, Sid2},replay_list = ReplayList} <- DelLogs],
%%    case Period == 1 of
%%        true ->
%%            update_ets(c_arena_elite_log_hall, NewLogs, reset_all),
%%            put(c_arena_elite_log_hall, NewLogs);
%%        _ ->
%%            update_ets(c_arena_elite_log_hall2, {ZondId, NewLogs}, all)
%%    end,
    update_ets(c_arena_elite_log_hall2, {ZondId, NewLogs}, ets),

    continue(StateName, State);
%% 获取日志
handle_info({get_log, RolePid, Sid}, StateName, State = #state{period = Period}) ->
%%    Logs = case Period == 1 of
%%        true -> util:get(c_arena_elite_log, []);
%%        _ ->
%%            ZondId = c_arena_elite_lib:get_srv_zone_id(Sid),
%%            c_arena_elite_lib:get_zone_log(ZondId)
%%    end,
    ZondId = c_arena_elite_lib:get_srv_zone_id(Sid),
    Logs = c_arena_elite_lib:get_zone_log(ZondId),

    ?DEBUG("推送数据:~w", [Logs]),
    role:apply(async, RolePid, {arena_elite_lib, push_c_log, [Logs, 2]}),
    continue(StateName, State);
%% 获取日志
handle_info({get_hall_log, RolePid, Lev, Sid}, StateName, State = #state{period = Period}) ->
    {Min, Max} = video_data:get_const(elite_lev_float_section),
    MinLev = Lev - Min,
    MaxLev = Lev + Max,
%%    Logs = case Period == 1 of
%%        true ->
%%            util:get(c_arena_elite_log_hall, []);
%%        _ ->
%%            ZondId = c_arena_elite_lib:get_srv_zone_id(Sid),
%%            c_arena_elite_lib:get_zone_hall_log(ZondId)
%%    end,
    ZondId = c_arena_elite_lib:get_srv_zone_id(Sid),
    Logs = c_arena_elite_lib:get_zone_hall_log(ZondId),

    PushLog = [Log || Log = #arena_elite_log{atk_lev = Lev1, def_lev = Lev2} <- Logs,
        (Lev1 >= MinLev andalso Lev1 =< MaxLev) orelse (Lev2 >= MinLev andalso Lev2 =< MaxLev)],
    {PushLog2, _} = list_util:split(30, PushLog),
    role:apply(async, RolePid, {arena_elite_lib, push_c_log, [PushLog2, 3]}),
    continue(StateName, State);

%% 刷新玩家数据
handle_info({update_arena_role_robot, PushRole = #c_e_role{id = Id = {RId, Sid}}}, StateName, State) ->
    TabName = tab(RId),
    case ets:lookup(TabName, Id) of
        [_|_] -> ok;
        _ ->
%%            ZoneId = c_arena_elite_lib:get_srv_zone_id(Sid),
            ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
            ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
            update_ets(TabName, PushRole#c_e_role{zid = ZoneId}, all)
    end,
    continue(StateName, State);

%% 赛季2未登陆的玩家 匹配池数据重新计算
handle_info({gm_calc_no_login_id, Ids}, StateName, State) ->
    Fun = fun({RId, Sid}, Acc) ->
        Tab = tab(RId),
        case catch ets:lookup(Tab, {RId, Sid}) of
            [ArenaRole = #c_e_role{elite_lev = ELev, power = Power, all_star = Star}|_] ->
                NewLev = arena_elite_data:get_ref_lev(ELev),
                Rio = arena_elite_data:get_constant(initial_win_rate) * 0.001,
                Score = arena_elite_data:get_all_score(NewLev),
                MatchPower = Score * arena_elite_data:get_constant(strength_var1) +
                    (Power * Rio * arena_elite_data:get_constant(strength_var2)) * min(Star, ?m_arena_elite_max_star) / arena_elite_data:get_constant(strength_var3),
                NewArenaRole = ArenaRole#c_e_role{match_power = MatchPower, elite_lev = NewLev, win_rio = Rio, score = Score},
                update_ets(Tab, NewArenaRole, all),
                [{RId, Sid} | Acc];
            _ ->
                Acc
        end
    end,
    UpdateList = lists:foldl(Fun, [], Ids),
    ?INFO("更新匹配池数据~w", [length(UpdateList)]),
    continue(StateName, State);

%% 刷新玩家数据
handle_info({update_arena_role2, PushRole = #c_e_role{id = {RId, Sid}}}, StateName, State) ->
%%    ZoneId = c_arena_elite_lib:get_srv_zone_id(Sid),
    ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
    ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
    update_ets(tab(RId), PushRole#c_e_role{zid = ZoneId}, all),
    continue(StateName, State);
handle_info({update_arena_role, PushRoleT = #c_e_role{id = {RId, Sid}}}, StateName, State = #state{period = Period}) ->
    ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
    ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
    PushRole = PushRoleT#c_e_role{zid = ZoneId},
    update_ets(tab(RId), PushRole, all),
%%    case Period == 1 of
%%        true ->
%%            RankList = util:get(arena_elite_rank, []),
%%            do_rank(PushRole, RankList, c_arena_elite_rank, Period);
%%        _ ->
%%            RankList = c_arena_elite_lib:get_zone_rank(Sid),
%%            do_rank(PushRole, RankList, c_arena_elite_rank2, Period)
%%    end,
    RankList = c_arena_elite_lib:get_zone_rank(Sid),
    do_rank(PushRole, RankList, c_arena_elite_rank2, Period),
    continue(StateName, State);

%% 刷新玩家数据
handle_info({update_arena_role_not_ver2, {Id = {RId, Sid}, Lev, Score, IsKing}}, StateName, State = #state{period = Period}) ->
    TabName = tab(RId),
    case ets:lookup(TabName, Id) of
        [ArenaRole|_] ->
            ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
            ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
            PushRole = ArenaRole#c_e_role{elite_lev = Lev, score = Score, is_king = IsKing, zid = ZoneId},
            update_ets(TabName, PushRole, all),
%%            case Period == 1 of
%%                true ->
%%                    RankList = util:get(arena_elite_rank, []),
%%                    do_rank(PushRole, RankList, c_arena_elite_rank, Period);
%%                _ ->
%%                    RankList = c_arena_elite_lib:get_zone_rank(Sid),
%%                    do_rank(PushRole, RankList, c_arena_elite_rank2, Period)
%%            end;
            RankList = c_arena_elite_lib:get_zone_rank(Sid),
            do_rank(PushRole, RankList, c_arena_elite_rank2, Period);
        _ ->
            ok
    end,
    continue(StateName, State);
handle_info({update_arena_role_not_ver, {Id = {RId, Sid}, Lev, Score, IsKing}}, StateName, State = #state{period = Period}) ->
    TabName = tab(RId),
    case ets:lookup(TabName, Id) of
        [ArenaRole|_] ->
            ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
            ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
            PushRole = ArenaRole#c_e_role{elite_lev = Lev, score = Score, is_king = IsKing, zid = ZoneId},
            update_ets(TabName, PushRole, all),

%%            case Period == 1 of
%%                true ->
%%                    RankList = util:get(arena_elite_rank, []),
%%                    do_rank(PushRole, RankList, c_arena_elite_rank, Period);
%%                _ ->
%%                    RankList = c_arena_elite_lib:get_zone_rank(Sid),
%%                    do_rank(PushRole, RankList, c_arena_elite_rank2, Period)
%%            end;
            RankList = c_arena_elite_lib:get_zone_rank(Sid),
            do_rank(PushRole, RankList, c_arena_elite_rank2, Period);

        _ ->
            ok
    end,
    continue(StateName, State);

%% 通知各个游戏服上传机器人数据
handle_info(sync_status_to_zone_update_robot, StateName, State) ->
    big_world_lib:cast(all, arena_elite_mgr, info, [sync_status_to_zone_update_robot]),
    continue(StateName, State);

%% 通知各个游戏服上传机器人数据
handle_info(update_match_power, StateName, State) ->
    update_match_power(?ARENA_ELITE_DETS_NUM),
    continue(StateName, State);

%% 通知各个游戏服上传机器人数据
handle_info(delete_zero_power, StateName, State) ->
    delete_zero_power(?ARENA_ELITE_DETS_NUM),
    continue(StateName, State);

%% 重置赛季广播
handle_info(sync_status_to_zone_clean, StateName, State = #state{ts = Ts, timeout = TimeOut, period = Period}) ->
    StartTime = sys_env:get(c_arena_elite_state_start_time, 0),
    cluster_lib:cast(all, arena_elite_mgr, info, [{sync_status_to_zone_clean, StateName, Ts, TimeOut, Period, StartTime}]),

    continue(StateName, State);

%% 同步精英赛阶段变化
handle_info(sync_status_to_zone, StateName, State = #state{ts = Ts, timeout = TimeOut, period = Period}) ->
    StartTime = sys_env:get(c_arena_elite_state_start_time, 0),
    cluster_lib:cast(all, arena_elite_mgr, info, [{sync_status_to_zone, StateName, Ts, TimeOut, Period, StartTime}]),

    continue(StateName, State);

%% 游戏服请求同步精英赛信息
handle_info({sync_data, FromPid}, StateName, State = #state{ts = Ts, timeout = TimeOut, period = Period}) ->
    StartTime = sys_env:get(c_arena_elite_state_start_time, 0),
    FromPid ! {sync_status_to_zone, StateName, Ts, TimeOut, Period, StartTime},
    continue(StateName, State);

%% 游戏服请求同步精英赛历史赛季
handle_info({sync_old_rank_data, Period, FromPid}, StateName, State) ->
    case ets:lookup(c_arena_old_elite_rank, Period) of
        [{_, undefined}|_] ->
            FromPid ! {sync_old_rank_data_to_zone, Period, []};
        [{_, L}|_] ->
            PushL = [{ZoneId, [RankInfo || RankInfo = #arena_elite_rank{rank = Rank}<- L2, Rank =< 10 andalso Rank>0]}||{ZoneId, L2} <- L],
            FromPid ! {sync_old_rank_data_to_zone, Period, PushL};
        _ ->
            skip
    end,
    continue(StateName, State);

%% 游戏服请求精英赛排行数据
handle_info(sync_rank_data, StateName, State) ->
    big_world_lib:cast(all, arena_elite_mgr, info, [{sync_rank_data, util:get(arena_elite_rank, [])}]),
    continue(StateName, State);
%%handle_info({sync_rank_data, FromPid, _Sid}, StateName, State = #state{period = 1}) ->
%%    case get(arena_elite_rank) of
%%        L when is_list(L) ->
%%            PushL = [RankInfo || RankInfo = #arena_elite_rank{rank = Rank}<- L, Rank =< 100 andalso Rank>0],
%%            FromPid ! {sync_rank_data, PushL};
%%        _ ->
%%            skip
%%    end,
%%    continue(StateName, State);
handle_info({sync_rank_data, FromPid, Sid}, StateName, State) ->
    L = c_arena_elite_lib:get_zone_rank(Sid),
    PushL = [RankInfo || RankInfo = #arena_elite_rank{rank = Rank}<- L, Rank =< 100 andalso Rank>0],
    FromPid ! {sync_rank_data, PushL},
    continue(StateName, State);

%% 同步精英赛历史赛季数据
handle_info({sync_old_rank_data_to_zone, Period}, StateName, State) ->
    case ets:lookup(c_arena_old_elite_rank, Period) of
        [{_, L}|_] ->
            PushL = [{ZoneId, [RankInfo || RankInfo = #arena_elite_rank{rank = Rank}<- L2, Rank =< 10 andalso Rank>0]}||{ZoneId, L2} <- L],
            big_world_lib:cast(all, arena_elite_mgr, info, [{sync_old_rank_data_to_zone, Period, PushL}]);
        _ ->
            skip
    end,
    continue(StateName, State);

%% 新赛季初始化处理
%%handle_info({init_new_period, 1}, StateName, State) ->
%%    %% 清空当前赛季排行榜
%%    ets:delete_all_objects(c_arena_elite_rank),
%%    dets:delete_all_objects(c_arena_elite_rank),
%%    RankList = case erase(arena_elite_rank) of
%%                   undefined -> [];
%%                   L -> L
%%               end,
%%    %% 保存历史赛季
%%    PushL = [RankInfo || RankInfo = #arena_elite_rank{rank = Rank}<- RankList, Rank =< 10 andalso Rank>0],
%%    update_ets(c_arena_old_elite_rank, {1, [{1, PushL}]}, all),
%%
%%    %% 清除大神风采日志/录像馆日志
%%    delete_log(),
%%
%%    continue(StateName, State);
handle_info({init_new_period, Period}, StateName, State) ->
    %% 清空当前赛季排行榜
    Fun = fun({ZondId, RankList}, Acc) ->
        PushL = [RankInfo || RankInfo = #arena_elite_rank{rank = Rank}<- RankList, Rank =< 10 andalso Rank>0],
        [{ZondId, PushL}|Acc]
    end,
    Lists = ets:foldl(Fun, [], c_arena_elite_rank2),
    update_ets(c_arena_old_elite_rank, {Period, Lists}, all),

    ets:delete_all_objects(c_arena_elite_rank2),
    dets:delete_all_objects(c_arena_elite_rank2),

    self() ! {sync_old_rank_data_to_zone, Period},

    c_arena_elite_lib:calc_zone(Period + 1),
    do_update_zone_id(?ARENA_ELITE_DETS_NUM),

    %% 清除大神风采日志/录像馆日志
    delete_log(),

    continue(StateName, State);

%% 处理9377战区问题专用
handle_info(init_9377_new_period, StateName, State = #state{period = Period}) ->
    %% 1、重置战区
    %% 2、清空当前赛季排行榜
    %% 3、清空当前赛季所有日志（大神风采和录像馆数据）
    %% 4、重置20个ets数据存储的角色信息的战区数据
    %% 5、通知游戏服获取本服新战区信息

    ?INFO("9377开始处理战区计算"),
    c_arena_elite_lib:calc_zone(Period),

    ets:delete_all_objects(c_arena_elite_rank2),
    dets:delete_all_objects(c_arena_elite_rank2),

    %% 清空当前赛季所有日志
    delete_log(),

    do_9377_update_zone_id(?ARENA_ELITE_DETS_NUM),

    big_world_lib:cast(all, arena_elite_mgr, info, [do_9377_update_zone_id]),

    ?INFO("9377开始处理战区计算完成"),
    continue(StateName, State);

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= idle ->
    continue(StateName, State#state{switch = S});

handle_info(_Info, StateName, State) ->
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    update_ets(c_arena_elite_rank, util:get(arena_elite_rank, []), reset_all),
    do_update_dets(?ARENA_ELITE_DETS_NUM),
    d_ets_lib:save(c_arena_elite_log2),
    d_ets_lib:save(c_arena_elite_log_hall2),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 空闲状态(仅在精英赛第一次更新的时候会进入)
idle(timeout, State) ->
    ?INFO("精英赛首次, 开始进入下半赛季常规赛", []),
    Ts = date:unixtime(ms),
    EndDay = arena_elite_data:get_constant(first_routine),
    TimeOut = date:now_diff(EndDay, {0, 0, 0}) * 1000,
    NewPeriod = 1,
    sys_env:save(c_arena_elite_state, {Ts, TimeOut, NewPeriod, first_routine}),
    sys_env:save(c_arena_elite_state_start_time, date:unixtime()),
    self() ! sync_status_to_zone,

    c_arena_elite_lib:calc_zone(NewPeriod),
    do_update_zone_id(?ARENA_ELITE_DETS_NUM),

    continue(first_routine, State#state{ts = Ts, timeout = TimeOut, period = NewPeriod});
idle(_Any, State) ->
    continue(first_routine, State).

%% 上半赛季常规赛
first_routine(do_clear, State = #state{}) ->
    Ts = date:unixtime(ms),
    TimeOut = date:week_next_diff([1], {0, 0, 0}) * 1000,
%%    TimeOut = 10 * 1000,
    NewPeriod = 0,
    Switch = idle,
    sys_env:save(c_arena_elite_state, {Ts, TimeOut, NewPeriod, Switch}),
    self() ! sync_status_to_zone_clean,

    ets:delete_all_objects(c_arena_elite_rank),
    dets:delete_all_objects(c_arena_elite_rank),

    ets:delete_all_objects(c_arena_old_elite_rank),
    dets:delete_all_objects(c_arena_old_elite_rank),

    ets:delete_all_objects(c_arena_elite_log),
    dets:delete_all_objects(c_arena_elite_log),

    put(c_arena_elite_log, []),
    put(arena_elite_rank, []),

    continue(idle, State#state{ts = Ts, timeout = TimeOut, period = NewPeriod});
first_routine(timeout, State = #state{period = Period}) ->
    ?INFO("进入第~w期上半赛季常规赛", [Period]),
    Ts = date:unixtime(ms),
    EndDay = arena_elite_data:get_constant(second_routine),
    TimeOut = date:now_diff(EndDay, {0, 0, 0}) * 1000,
%%    do_reward(new_period),
    sys_env:save(c_arena_elite_state, {Ts, TimeOut, Period, second_routine}),
    self() ! sync_status_to_zone,
    continue(second_routine, State#state{ts = Ts, timeout = TimeOut});
first_routine(_Any, State) ->
    continue(first_routine, State).

%% 下半赛季常规赛
second_routine(timeout, State = #state{period = Period}) ->
    ?INFO("下半赛季常规赛结束, 开始进入下半赛季王者赛", []),
    Ts = date:unixtime(ms),
    EndDay = arena_elite_data:get_constant(second_king),
    TimeOut = date:now_diff(EndDay, {0, 0, 0}) * 1000,
    sys_env:save(c_arena_elite_state, {Ts, TimeOut, Period, second_king}),
    self() ! sync_status_to_zone,
    continue(second_king, State#state{ts = Ts, timeout = TimeOut});
second_routine(_Any, State) ->
    continue(second_routine, State).

%% 下半赛季王者赛
second_king(timeout, State = #state{period = Period}) ->
    ?INFO("下半赛季王者赛结束, 开始进入新赛季上半赛季常规赛", []),
    Ts = date:unixtime(ms),
    EndDay = arena_elite_data:get_constant(first_routine),
    TimeOut = date:now_diff(EndDay, {0, 0, 0}) * 1000,
    catch do_reward(Period),
    NewPeriod = Period + 1,
    sys_env:save(c_arena_elite_state, {Ts, TimeOut, NewPeriod, first_routine}),
    sys_env:save(c_arena_elite_state_start_time, date:unixtime()),

    self() ! sync_status_to_zone,

    self() ! {init_new_period, Period},

    continue(first_routine, State#state{ts = Ts, timeout = TimeOut, period = NewPeriod});
second_king(_Any, State) ->
    continue(second_king, State).

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {next_state, StateName, State, max(1, Ts + Timeout - Ms)}.
continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {reply, Reply, StateName, State, max(1, Ts + Timeout - Ms)}.

%%--------------------------------------------
%% 内部方法
%%--------------------------------------------
%% ets数据版本转换
do_ver({c_e_role, Ver = 1, Id, Name, Power, Lev, Face, Look_id, Score, Elite_lev, Avatar_id, IsKing}) ->
%%    BaseScore = arena_elite_data:get_targer_score(Power),
    MatchPower = Score * arena_elite_data:get_constant(strength_var1) +  Power * arena_elite_data:get_constant(strength_var2),
    do_ver({c_e_role, Ver + 1, Id, Name, Power, Lev, Face, Look_id, Score, Elite_lev, Avatar_id, IsKing, MatchPower});
do_ver({c_e_role, Ver = 2, Id, Name, Power, Lev, Face, Look_id, Score, Elite_lev, Avatar_id, IsKing, MatchPower}) ->
    Star = arena_elite_data:get_constant(strength_var3),
    Rio = 0.5,
    Zid = get_zid(Id),
    do_ver({c_e_role, Ver + 1, Id, Name, Power, Lev, Face, Look_id, Score, Elite_lev, Avatar_id, IsKing, MatchPower, Star, Rio, Zid});
do_ver({c_e_role, Ver = 3, Id, Name, Power, Lev, Face, Look_id, Score, Elite_lev, Avatar_id, IsKing, MatchPower, Star, Rio, Zid}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_ver({c_e_role, Ver + 1, Id, Name, Power, Lev, Face, Look_id, Score, Elite_lev, Avatar_id, IsKing, MatchPower, Star, Rio, Zid, FaceUpdateTime, FaceFile});
do_ver(Data = #c_e_role{ver = ?c_arena_arena_elite_role_ver, score = Score, power = Power, all_star = Star, win_rio = Rio}) ->
    MatchPower = Score * arena_elite_data:get_constant(strength_var1) +  (Power * Rio * arena_elite_data:get_constant(strength_var2)) * Star / arena_elite_data:get_constant(strength_var3),
    Data#c_e_role{match_power = MatchPower}.

%% 获取战区id
get_zid(Id = {_, Sid}) ->
    case c_arena_elite_lib:get_srv_zone_id(Id) of
        ZoneId when is_integer(ZoneId) ->
            ZoneId;
        _ ->
            [_, Zid] = string_util:explode(Sid, "_"),
            (list_to_integer(Zid) - 1) div 200 + 1
    end.

%% 重新计算匹配战力
update_match_power(0) -> ok;
update_match_power(N) ->
    TabName = tab(N),
    Fun =
        fun(Data = #c_e_role{id = Id = {_, Sid}, power = Power, score = Score, win_rio = Rio, all_star = Star}) ->
            MatchPower = Score * arena_elite_data:get_constant(strength_var1) +
                (Power * Rio * arena_elite_data:get_constant(strength_var2)) * min(Star, ?m_arena_elite_max_star) / arena_elite_data:get_constant(strength_var3),
            NewData = Data#c_e_role{match_power = MatchPower, all_star = min(Star, ?m_arena_elite_max_star)},
            ?DEBUG("重新计算匹配战力:~w", [{Score, Power, MatchPower}]),
            update_ets(TabName, NewData, all),
            continue
        end,
    dets:traverse(TabName, Fun),
    update_match_power(N - 1).

%% 重新计算匹配战区
do_update_zone_id(0) -> ok;
do_update_zone_id(N) ->
    TabName = tab(N),
    Fun = fun(Data = #c_e_role{id = Id = {_, Sid}, elite_lev = ELev, power = Power, all_star = Star}, Acc) ->
        ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
        ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
        NewLev = arena_elite_data:get_ref_lev(ELev),
        Rio = arena_elite_data:get_constant(initial_win_rate) * 0.001,
        Score = arena_elite_data:get_all_score(NewLev),
        MatchPower = Score * arena_elite_data:get_constant(strength_var1) +
            (Power * Rio * arena_elite_data:get_constant(strength_var2)) * min(Star, ?m_arena_elite_max_star) / arena_elite_data:get_constant(strength_var3),

        NewData = Data#c_e_role{zid = ZoneId, is_king = ?false, match_power = MatchPower, elite_lev = NewLev, win_rio = Rio, score = Score},
%%                ?DEBUG("重新计算匹配战区:~w", [{Id, ZoneId}]),
        [NewData | Acc]
    end,
    List = ets:foldl(Fun, [], TabName),
    update_ets(TabName, List, ets),
    do_update_zone_id(N - 1).

%% 9377数据处理 只处理战区 不处理其他
do_9377_update_zone_id(0) -> ok;
do_9377_update_zone_id(N) ->
    TabName = tab(N),
    Fun = fun(Data = #c_e_role{id = {_, Sid}}, Acc) ->
        ZoneIdT = c_arena_elite_lib:get_srv_zone_id(Sid),
        ZoneId = util:if_true(is_integer(ZoneIdT), ZoneIdT, 1),
        NewData = Data#c_e_role{zid = ZoneId},
%%                ?DEBUG("重新计算匹配战区:~w", [{Id, ZoneId}]),
        [NewData | Acc]
          end,
    List = ets:foldl(Fun, [], TabName),
    update_ets(TabName, List, ets),
    do_9377_update_zone_id(N - 1).

%% 关闭进程时同步匹配池数据
do_update_dets(0) -> ok;
do_update_dets(N) ->
    TabName = tab(N),
    dets:insert(TabName, ets:tab2list(TabName)),
    do_update_dets(N - 1).

%% 删除0战力数据
delete_zero_power(0) -> ok;
delete_zero_power(N) ->
    TabName = tab(N),
    Fun =
        fun(#c_e_role{id = Id, power = Power}) ->
            case Power == 0 of
                true ->
                    ets:delete(TabName, Id),
                    dets:delete(TabName, Id);
                _ ->
                    ok
            end,
            continue
        end,
    dets:traverse(TabName, Fun),
    delete_zero_power(N - 1).

%% 启动精英赛ets
open_ets(0) -> ok;
open_ets(N) ->
    TabName = tab(N),
    dets:open_file(TabName, [{file, lists:concat(["./dets/c_arena_elite_role_", N, ".dets"])}, {keypos, #c_e_role.id}, {type, set}]),
    ets:new(TabName, [set, named_table, public, {keypos, #c_e_role.id}]),
    Fun =
        fun(Data) ->
            NewData = do_ver(Data),
            update_ets(TabName, NewData, all),
            continue
        end,
    dets:traverse(TabName, Fun),
    open_ets(N - 1).

%% DETS
tab(1) -> c_arena_elite_role_1;
tab(2) -> c_arena_elite_role_2;
tab(3) -> c_arena_elite_role_3;
tab(4) -> c_arena_elite_role_4;
tab(5) -> c_arena_elite_role_5;
tab(6) -> c_arena_elite_role_6;
tab(7) -> c_arena_elite_role_7;
tab(8) -> c_arena_elite_role_8;
tab(9) -> c_arena_elite_role_9;
tab(10) -> c_arena_elite_role_10;
tab(11) -> c_arena_elite_role_11;
tab(12) -> c_arena_elite_role_12;
tab(13) -> c_arena_elite_role_13;
tab(14) -> c_arena_elite_role_14;
tab(15) -> c_arena_elite_role_15;
tab(16) -> c_arena_elite_role_16;
tab(17) -> c_arena_elite_role_17;
tab(18) -> c_arena_elite_role_18;
tab(19) -> c_arena_elite_role_19;
tab(20) -> c_arena_elite_role_20;
tab(N) when N > ?ARENA_ELITE_DETS_NUM -> tab(N rem ?ARENA_ELITE_DETS_NUM + 1).

%% 计算排行
do_rank(#c_e_role{elite_lev = EliteLev, score = Score}, _RankList, _TabName, _Period) when EliteLev == 1 andalso Score == 0 -> ok;
do_rank(PushRole = #c_e_role{id = RoleId = {_, Sid}, elite_lev = EliteLev, score = Score}, RankList, TabName, Period) ->
%%    RankList = util:get(arena_elite_rank, []),
    {LastEliteLev, LastScore} = case lists:keyfind(500, #arena_elite_rank.rank, RankList) of
             #arena_elite_rank{score = ScoreT, elite_lev = EliteLevT} ->
                 {EliteLevT, ScoreT};
             _ ->
                 {1, 0}
         end,
    case lists:keymember(RoleId, #arena_elite_rank.id, RankList) == false andalso not (EliteLev > LastEliteLev orelse (EliteLev == LastEliteLev andalso Score > LastScore)) of
        true ->
            ok;
        _ ->
            RankRole = to_arena_rank(PushRole),
%%            RankList1 = lists:keystore(RoleId, #arena_elite_rank.id, RankList, RankRole),
            RankList2 = list_util:add_sort(lists:reverse(RankList), RankRole, lists:reverse([{asc, #arena_elite_rank.time}, #arena_elite_rank.score, #arena_elite_rank.elite_lev]), #arena_elite_rank.id),
%%            RankList2 = util:keys_sort([{asc, #arena_elite_rank.time}, #arena_elite_rank.score, #arena_elite_rank.elite_lev], RankList1),
%%            Fun = fun(ArenaRank = #arena_elite_rank{}, {Rank, Acc}) ->
%%                case Rank > 500 of
%%                    false ->
%%                        {Rank+1, [ArenaRank#arena_elite_rank{rank = Rank} | Acc]};
%%                    _ ->
%%                        {Rank, Acc}
%%                end
%%            end,
%%            {_, NewRankList} = lists:foldl(Fun, {1, []}, RankList2),
            NewRankList = set_idx(RankList2, #arena_elite_rank.rank, 1, []),
%%            case Period == 1 of
%%                true ->
%%                    update_ets(TabName, NewRankList, reset_all),
%%                    put(arena_elite_rank, NewRankList);
%%                _ ->
%%                    update_ets(TabName, {c_arena_elite_lib:get_srv_zone_id(Sid), NewRankList}, all)
%%            end
            update_ets(TabName, {c_arena_elite_lib:get_srv_zone_id(Sid), NewRankList}, all)

    end.
set_idx([], _Pos, _Idx, L) ->
    L;
set_idx(_, _Pos, Idx, L) when Idx > 500 ->
    L;
set_idx([I | T], Pos, Idx, L) ->
    set_idx(T, Pos, Idx + 1, [setelement(Pos, I, Idx) | L]).

to_arena_rank(#c_e_role{id = RoleId, name = Name, lev = Lev, face = Face, face_update_time = FaceUpdateTime, face_file = FaceFile, power = Power, look_id = LookId, score = Score, elite_lev = EliteLev, avatar_id = AvatarId}) ->
    #arena_elite_rank{
        id = RoleId                 %%  排名
        ,name = Name                %%  角色名
        ,lev = Lev                  %%  等级
        ,face = Face                %%  头像
        ,power = Power              %%  战力
        ,look_id = LookId            %%  形象ID
        ,score = Score              %%  积分
        ,elite_lev = EliteLev       %%  段位
        ,avatar_id = AvatarId       %%  头像框
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
    }.

%% 赛季结算
%%do_reward(Period = 1) ->
%%    Fun = fun(#arena_elite_rank{rank = Rank, elite_lev = ELev, id = Id = {_, SrvId}}, Acc) ->
%%        HonorId = arena_elite_data:get_honor_id(Rank),
%%        LimitLev =arena_elite_data:get_rank_limit_lev(Rank),
%%        case honor_data:get(HonorId) of
%%            #honor_data{name = HonorName} when ELev >= LimitLev ->
%%                Msg1 = {string, {blue, util:fbin(?T("超凡段位赛(S~w)"), [Period])}},
%%                Msg2 = {string, {blue, util:fbin(?T("第~w名"), [Rank])}},
%%                Msg3 = {string, {orange, util:fbin(?T("【~ts】"), [HonorName])}},
%%                Content = color:msg(?T("尊敬的冒险者大人，恭喜您在~ts中获得~ts的骄人成绩！特此~ts称号，荣誉属于强者！干杯！"),
%%                    [Msg1, Msg2, Msg3]),
%%                LogMsg = util:fbin("超凡段位赛排名结算奖励[rank:~w]", [Rank]),
%%                Mail = {?T("超凡段位赛荣耀奖励"), Content, [], [], LogMsg},
%%                big_world_lib:cast({big_world, SrvId}, mail, local_send, [Id, Mail]),
%%                Acc;
%%            _ ->
%%                Acc
%%        end
%%    end,
%%    RankList = util:get(arena_elite_rank, []),
%%    lists:foldl(Fun, [], RankList);
do_reward(Period) ->
    Fun = fun(#arena_elite_rank{rank = Rank, elite_lev = ELev, id = Id = {_, SrvId}}, Acc) ->
        HonorId = arena_elite_data:get_honor_id(Rank),
        case HonorId > 0 of
            true ->
                LimitLev =arena_elite_data:get_rank_limit_lev(Rank),
                case honor_data:get(HonorId) of
                    #honor_data{name = HonorName} when ELev >= LimitLev ->
                        Msg1 = {string, {blue, util:fbin(?T("超凡段位赛(S~w)"), [Period])}},
                        Msg2 = {string, {blue, util:fbin(?T("第~w名"), [Rank])}},
                        Msg3 = {string, {orange, util:fbin(?T("【~ts】"), [HonorName])}},
                        Content = color:msg(?T("尊敬的冒险者大人，恭喜您在~ts中获得~ts的骄人成绩！特此~ts称号，荣誉属于强者！干杯！"),
                            [Msg1, Msg2, Msg3]),
                        LogMsg = util:fbin("超凡段位赛排名结算奖励[rank:~w]", [Rank]),
                        Mail = {?T("超凡段位赛荣耀奖励"), Content, [], [], LogMsg},
                        big_world_lib:cast({big_world, SrvId}, mail, local_send, [Id, Mail]),
                        Acc;
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    Fun0 = fun({ZondId, List}, Acc) ->
        case is_integer(ZondId) of
            true ->
                lists:foldl(Fun, [], List),
                Acc;
            _ ->
                Acc
        end
    end,
    ets:foldl(Fun0, [], c_arena_elite_rank2).

%% 删除日志处理
delete_log() ->
    Fun = fun(#arena_elite_log{atk_id = {_, Sid}, replay_list = ReplayList}, Acc) ->
        Ids = [Temp ||{_, #arena_replay_info{id = Temp}} <- ReplayList],
        NIds =
        case lists:keyfind(Sid, 1, Acc) of
            {_, OIds} ->
                Ids ++ OIds;
            _ -> Ids
        end,
        lists:keystore(Sid, 1, Acc, {Sid, NIds})
    end,
    L = ets:foldl(Fun, [], c_arena_elite_log_hall),
    L2 = ets:foldl(Fun, [], c_arena_elite_log),

    Fun2 = fun({_ZondId, Logs}, Acc) ->
        LTemp = lists:foldl(Fun, [], Logs),
        LTemp ++ Acc
    end,
    L3 = ets:foldl(Fun2, [], c_arena_elite_log_hall2),
    L4 = ets:foldl(Fun2, [], c_arena_elite_log2),
    [big_world_lib:cast({big_world, Sid}, combat_replay_mgr, dec_replay_reference, [Ids])|| {Sid, Ids} <- L],
    [big_world_lib:cast({big_world, Sid}, combat_replay_mgr, dec_replay_reference, [Ids])|| {Sid, Ids} <- L2],
    [big_world_lib:cast({big_world, Sid}, combat_replay_mgr, dec_replay_reference, [Ids])|| {Sid, Ids} <- L3],
    [big_world_lib:cast({big_world, Sid}, combat_replay_mgr, dec_replay_reference, [Ids])|| {Sid, Ids} <- L4],
    ets:delete_all_objects(c_arena_elite_log_hall),
    dets:delete_all_objects(c_arena_elite_log_hall),
    ets:delete_all_objects(c_arena_elite_log),
    dets:delete_all_objects(c_arena_elite_log),
    ets:delete_all_objects(c_arena_elite_log_hall2),
    dets:delete_all_objects(c_arena_elite_log_hall2),
    ets:delete_all_objects(c_arena_elite_log2),
    dets:delete_all_objects(c_arena_elite_log2).
%%get_content(new_period, Rank, LimitRank) when Rank =< LimitRank andalso Rank > 0 ->
%%    Msg1 = {string, {blue, ?T("精英段位赛（下半赛季）")}},
%%    Msg2 = {string, {blue, util:fbin(?T("第~w名"), [Rank])}},
%%    Msg3 = {string, {red, ?T("【神器幻化皮肤】")}},
%%    color:msg(?T("尊敬的冒险者大人，由于您的出色表现，您在豪强云集的~ts中脱颖而出获得~ts的殊荣！以下是排名结算奖励，此外还解锁了~ts，极大加强神器的力量！欢呼吧！荣耀归属于强者！"),
%%        [Msg1, Msg2, Msg3]);
%%get_content(new_period, Rank, _LimitRank) ->
%%    Msg1 = {string, {blue, ?T("精英段位赛（下半赛季）")}},
%%    Msg2 = {string, {blue, util:fbin(?T("第~w名"), [Rank])}},
%%    color:msg(?T("尊敬的冒险者大人，由于您的出色表现，您在豪强云集的~ts中脱颖而出获得~ts的殊荣！以下是排名结算奖励，欢呼吧！荣耀归属于强者！   "), [Msg1, Msg2]);
%%get_content(period, Rank, LimitRank) when Rank =< LimitRank andalso Rank > 0 ->
%%    Msg1 = {string, {blue, ?T("精英段位赛（上半赛季）")}},
%%    Msg2 = {string, {blue, util:fbin(?T("第~w名"), [Rank])}},
%%    Msg3 = {string, {red, ?T("【神器幻化皮肤】")}},
%%    color:msg(?T("尊敬的冒险者大人，由于您的出色表现，您在豪强云集的~ts中脱颖而出获得~ts的殊荣！以下是排名结算奖励，此外还解锁了~ts，极大加强神器的力量！欢呼吧！荣耀归属于强者！"),
%%        [Msg1, Msg2, Msg3]);
%%get_content(_, Rank, _LimitRank) ->
%%    Msg1 = {string, {blue, ?T("精英段位赛（上半赛季）")}},
%%    Msg2 = {string, {blue, util:fbin(?T("第~w名"), [Rank])}},
%%    color:msg(?T("尊敬的冒险者大人，由于您的出色表现，您在豪强云集的~ts中脱颖而出获得~ts的殊荣！以下是排名结算奖励，欢呼吧！荣耀归属于强者！   "), [Msg1, Msg2]).
