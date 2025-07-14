%%----------------------------------------------------
%% 日志管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_log_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0, save_log/1, get_log/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("arena_elite.hrl").
-include("combat.hrl").

%% @doc 保存录像
save_log({RoleId, CombatLog}) ->
    info({add_log, RoleId, CombatLog, false});
save_log({RoleId, Power, TarPower, CombatLog = #arena_elite_log{atk_elite_lev = Lev1, def_rank = Lev2}}) ->
    LimitPower = video_data:get_const(elite_battlenum_conditon),
    DiffPower = util:abs(Power - TarPower),
    LimitLev = video_data:get_const(elitelev_conditon),
    MaxPower = max(Power, TarPower),
    Flag =
    case (DiffPower / MaxPower) =< (LimitPower/1000) of
        true when Lev1 >= LimitLev orelse Lev2 >= LimitLev ->
            true;
        _ ->
            false
    end,
    info({add_log, RoleId, CombatLog, Flag});
save_log(CombatLog = #arena_elite_log{atk_id = Id}) ->
    info({add_log, Id, CombatLog, false}).

%% @doc 获取自己录像日志信息
get_log(Id) ->
    case ets:lookup(role_arena_elite_log, Id) of
        [#role_arena_elite_log{list = List}|_] ->
            List,
            [arena_elite_ver:do_log_list_ver(T) || T <- List];
        _ ->
            case dets:lookup(role_arena_elite_log, Id) of
                [Log = #role_arena_elite_log{list = List}|_] ->
                    NList = [arena_elite_ver:do_log_list_ver(T) || T <- List],
                    ets:insert(role_arena_elite_log, Log#role_arena_elite_log{list = NList}),
                    NList;
                _ ->
                    []
            end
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
    %% 精英赛日志
    dets:open_file(role_arena_elite_log, [{file, "./dets/role_arena_elite_log.dets"}, {keypos, #role_arena_elite_log.id}, {type, set}]),
    ets:new(role_arena_elite_log, [set, named_table, public, {keypos, #role_arena_elite_log.id}]),
%%    ets:from_dets(role_arena_elite_log, role_arena_elite_log),
%%    Fun =
%%        fun(Data) ->
%%            NewData = arena_elite_ver:do_log_ver(Data),
%%            ets:insert(role_arena_elite_log, NewData),
%%            dets:insert(role_arena_elite_log, NewData),
%%            continue
%%        end,
%%    dets:traverse(role_arena_elite_log, Fun),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 增加日志
handle_info({add_log, RoleId, CombatLog = #arena_elite_log{atk_id = Id = {_, Sid}, ret = Ret, def_id = Id2, replay_list = ReplayList}, Flag}, State = #state{}) ->
    Logs = get_log(RoleId),
    LogId = case Logs of
                [#arena_elite_log{id = LogId1} | _] when LogId1 < 30 -> LogId1 + 1;
                _ -> 1
            end,
%%    cluster_lib:cast(ReplaySrvId, combat_replay_mgr, acc_replay_reference, [NReplayId]),
    ZoneId = arena_elite_mgr:get_zid(RoleId),
    ARank = arena_elite_mgr:get_role_ranks(Id, ZoneId),
    BRank = arena_elite_mgr:get_role_ranks(Id2, ZoneId),
%%    ARank = arena_elite_mgr:get_role_ranks(Id),
%%    BRank = arena_elite_mgr:get_role_ranks(Id2),
    NewLogData = CombatLog#arena_elite_log{id = LogId, atk_rank = ARank, def_rank = BRank},

    case RoleId == Id of
        true -> skip;
        _ ->
            [cluster_lib:cast(Sid, combat_replay_mgr, acc_replay_reference, [Temp]) || {_, #arena_replay_info{id = Temp}} <- ReplayList]
    end,
%%    [combat_replay_mgr:acc_replay_reference(Temp) || {_, #arena_replay_info{id = Temp}} <- ReplayList],
    {NewLogs, DelLogs} = list_util:split(20, [NewLogData | Logs]),
    [[cluster_lib:cast(SidT, combat_replay_mgr, dec_replay_reference, [Temp])||{_, #arena_replay_info{id = Temp}} <- ReplayListT] || #arena_elite_log{atk_id = {_, SidT}, replay_list = ReplayListT} <- DelLogs],
%%    [[combat_replay_mgr:dec_replay_reference(Temp)||{_, #arena_replay_info{id = Temp}} <- ReplayListT] || #arena_elite_log{replay_list = ReplayListT} <- DelLogs],
    ets:insert(role_arena_elite_log, #role_arena_elite_log{id = RoleId, list = NewLogs}),
    dets:insert(role_arena_elite_log, #role_arena_elite_log{id = RoleId, list = NewLogs}),
    %% 判断是否保存在大神风采录像(目前保存双方日志, 只在进攻方处理)
    case ARank =< 100 andalso Ret == ?COMBAT_RESULT_WIN andalso ARank>0 andalso RoleId == Id of
        true ->
            [cluster_lib:cast(Sid, combat_replay_mgr, acc_replay_reference, [Temp]) || {_, #arena_replay_info{id = Temp}} <- ReplayList],
%%            [combat_replay_mgr:acc_replay_reference(Temp) || {_, #arena_replay_info{id = Temp}} <- ReplayList],
            big_world_lib:cast(center, c_arena_elite_mgr, info, [{add_log, NewLogData}]);
        _ ->
            ok
    end,
    case Flag of
        true ->
            big_world_lib:cast(center, c_arena_elite_mgr, info, [{add_log_hall, NewLogData}]);
        _ -> ok
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
