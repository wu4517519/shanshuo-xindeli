%%----------------------------------------------------
%% 护送日志管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(escort_log_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_log/2
]).
-record(state, {}).
-include("common.hrl").
-include("escort.hrl").

%% @doc 获取日志
-spec get_log(role_id(), pos_integer()) -> list().
get_log(RoleId, Pos) ->
    try
        ets:lookup_element(escort_log_data, RoleId, Pos)
    catch
        _:_ ->
            case dets:lookup(escort_log_data, RoleId) of
                [R] ->
                    R1 = tuple_util:convert_data(R, #escort_plunder_role{}),
                    ets:insert(escort_log_data, R1),
                    element(Pos, R1);
                _ ->
                    ets:insert_new(escort_log_data, #escort_plunder_role{id = RoleId}),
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
    dets:open_file(escort_log_data, [{file, "./dets/escort_log_data.dets"}, {keypos, #escort_plunder_role.id}]),
    ets:new(escort_log_data, [set, named_table, public, {keypos, #escort_plunder_role.id}]),
    Fun = fun(E = #escort_plunder_role{def_logs = DefLogsT, atk_logs = AtkLogsT}, Acc) ->
        DefLogs = do_escort_log_ver(DefLogsT, []),
        AtkLogs = do_escort_log_ver(AtkLogsT, []),
        NewDefLogs = [Log#escort_plunder_log{combat_role = []} || Log <- DefLogs],
        NewAtkLogs = [Log#escort_plunder_log{combat_role = []} || Log <- AtkLogs],
        [E#escort_plunder_role{def_logs = NewDefLogs, atk_logs = NewAtkLogs} | Acc]
    end,
    List = dets:foldl(Fun, [], escort_log_data),
    ets:insert(escort_log_data, List),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call({can_atk_back, RoleId, TarRoleId, LogId}, _From, State) ->
    Now = date:unixtime(),
    Logs = get_log(TarRoleId, #escort_plunder_role.def_logs),
    case lists:keyfind(LogId, #escort_plunder_log.id, Logs) of
        Log = #escort_plunder_log{atk_ret = 0, help_time = HelpTime, combat_role = []} when Now >= HelpTime andalso RoleId == TarRoleId ->
            {reply, {ok, Log}, State};
        Log = #escort_plunder_log{atk_ret = 0, help_time = HelpTime, combat_role = []} when Now < HelpTime andalso RoleId =/= TarRoleId ->
            NewLogs = lists:keystore(LogId, #escort_plunder_log.id, Logs, Log#escort_plunder_log{combat_role = [RoleId]}),
            ets:update_element(escort_log_data, TarRoleId, [{#escort_plunder_role.def_logs, NewLogs}]),
            {reply, {ok, Log}, State};
        #escort_plunder_log{atk_ret = 1} ->
            {reply, {false, ?T("已成功复仇")}, State};
        #escort_plunder_log{atk_ret = 2} ->
            {reply, {false, ?T("复仇次数达到上限,不能继续复仇")}, State};
        #escort_plunder_log{combat_role =  [_ | _]} ->
            {reply, {false, ?T("已有其他玩家在战斗")}, State};
        #escort_plunder_log{help_time = HelpTime} when Now >= HelpTime andalso RoleId =/= TarRoleId ->
            {reply, {false, ?T("不在求助时间内, 不能帮助复仇")}, State};
        #escort_plunder_log{help_time = HelpTime} when Now =< HelpTime andalso RoleId == TarRoleId ->
            {reply, {false, ?T("求助时间内, 不能复仇")}, State};
        _ ->
            {reply, {false, ?T("当前状态无法复仇")}, State}
    end;

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 被掠夺日志
handle_info({add_log, Id, LogData = #escort_plunder_log{replay_id = NReplayId}, Pos}, State) ->
    Logs = get_log(Id, Pos),
    LogId = case Logs of
        [#escort_plunder_log{id = LogId1} | _] when LogId1 < 100 -> LogId1 + 1;
        _ -> 1
    end,
    combat_replay_mgr:acc_replay_reference(NReplayId),
    {NewLogs, DelLogs} = list_util:split(?escort_max_log_num, [LogData#escort_plunder_log{id = LogId} | Logs]),
    [combat_replay_mgr:dec_replay_reference(ReplayId) || #escort_plunder_log{replay_id = ReplayId} <- DelLogs],
    ets:update_element(escort_log_data, Id, [{Pos, NewLogs}]),
    {noreply, State};

%% 复仇成功
handle_info({atk_back_win, Id, LogId, RolePid}, State) ->
    Logs = get_log(Id, #escort_plunder_role.def_logs),
    case lists:keyfind(LogId, #escort_plunder_log.id, Logs) of
        Log = #escort_plunder_log{atk_ret = 0} ->
            NewAtkRet = 1,
            NewLogs = lists:keystore(LogId, #escort_plunder_log.id, Logs, Log#escort_plunder_log{atk_ret = NewAtkRet}),
            ets:update_element(escort_log_data, Id, [{#escort_plunder_role.def_logs, NewLogs}]),
            role:apply(async, RolePid, {escort, ref_log, [LogId]});
        _ ->
            ok
    end,
    {noreply, State};

%% 复仇失败
handle_info({atk_back_loss, Id, LogId, RolePid}, State) ->
    Logs = get_log(Id, #escort_plunder_role.def_logs),
    case lists:keyfind(LogId, #escort_plunder_log.id, Logs) of
        Log = #escort_plunder_log{atk_count = AtkCount, atk_ret = 0} ->
            NewAtkCount = AtkCount + 1,
            NewAtkRet = util:if_true(NewAtkCount >= ?escort_max_single_revenge_limit, 2, 0),
            NewLogs = lists:keystore(LogId, #escort_plunder_log.id, Logs, Log#escort_plunder_log{atk_count = NewAtkCount, atk_ret = NewAtkRet, combat_role = []}),
            ets:update_element(escort_log_data, Id, [{#escort_plunder_role.def_logs, NewLogs}]),
            role:apply(async, RolePid, {escort, ref_log, [LogId]});
        _ ->
            ok
    end,
    {noreply, State};

%% 帮助失败 删除正在挑战玩家
handle_info({del_combat_role, Id, LogId}, State) ->
    Logs = get_log(Id, #escort_plunder_role.def_logs),
    case lists:keyfind(LogId, #escort_plunder_log.id, Logs) of
        Log = #escort_plunder_log{} ->
            NewLogs = lists:keystore(LogId, #escort_plunder_log.id, Logs, Log#escort_plunder_log{combat_role = []}),
            ets:update_element(escort_log_data, Id, [{#escort_plunder_role.def_logs, NewLogs}]);
        _ ->
            ok
    end,
    {noreply, State};

%% 求助成功
handle_info({do_help, Id, LogId, RolePid}, State) ->
    Logs = get_log(Id, #escort_plunder_role.def_logs),
    Now = date:unixtime(),
    case lists:keyfind(LogId, #escort_plunder_log.id, Logs) of
        Log = #escort_plunder_log{help_count = Count} ->
            NewLogs = lists:keystore(LogId, #escort_plunder_log.id, Logs, Log#escort_plunder_log{help_count = Count + 1, help_time = Now + escort_data:const(request_colddown)}),
            ets:update_element(escort_log_data, Id, [{#escort_plunder_role.def_logs, NewLogs}]),
            role:apply(async, RolePid, {escort, ref_log, [LogId]});
        _ ->
            ok
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    L = ets:tab2list(escort_log_data),
    dets:insert(escort_log_data, L),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 日志数据版本转换 2018/09/10增加录像replay_id
do_escort_log_ver([], L) ->
    L;
do_escort_log_ver([Log = #escort_plunder_log{} | Other], L) ->
    do_escort_log_ver(Other, [Log | L]);
do_escort_log_ver([{escort_plunder_log, Id ,Quality, Rid, Name, GuildName, Face, Lev, Sex, Power, AvatarId, Ret, AtkRet, Items, Time, AtkCount, HelpCount, HelpTime, FormationType, FormationLev, PosInfo, CombatRole, Ext} | Other], L) ->
    Log = #escort_plunder_log{
        id = Id
        ,quality = Quality
        ,rid = Rid
        ,name = Name
        ,guild_name = GuildName
        ,face = Face
        ,lev = Lev
        ,sex = Sex
        ,power = Power
        ,avatar_id = AvatarId
        ,ret = Ret
        ,atk_ret = AtkRet
        ,items = Items
        ,time = Time
        ,atk_count = AtkCount
        ,help_count = HelpCount
        ,help_time = HelpTime
        ,formation_type = FormationType
        ,formation_lev = FormationLev
        ,pos_info = PosInfo
        ,combat_role = CombatRole
        ,replay_id = 0
        ,ext = Ext
    },
    do_escort_log_ver([Log | Other], L);
do_escort_log_ver([Log | _], _L) ->
    ?ERR("===错误的日志信息:~w ===", [Log]),
    false.
