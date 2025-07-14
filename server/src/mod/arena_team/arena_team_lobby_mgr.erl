%%----------------------------------------------------
%% 组队竞技场队伍大厅管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_lobby_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_team_list/1
]).
-record(state, {next_id = 1, srv_id = <<>>}).
-include("common.hrl").
-include("arena_team.hrl").
-include("role.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc  查找队伍信息
-spec get_team_list(#role{}) -> list().
get_team_list(_Role = #role{lev = Lev, power = Power, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    Fun1 = ets:fun2ms(fun(Team = #arena_team{is_sign = IsSign, join_num = JoinNum, id = IdT, team_limit_power = LimitPower, team_limit_lev = LimitLev})
        when  IsSign == ?false
        andalso IdT =/= TeamId
        andalso JoinNum < 3
        andalso Power >= LimitPower
        andalso Lev >= LimitLev
        -> Team end),
    Fun2 = ets:fun2ms(fun(Team = #arena_team{is_sign = IsSign, join_num = JoinNum, id = IdT, team_limit_power = LimitPower, team_limit_lev = LimitLev})
        when  IsSign == ?false
        andalso IdT =/= TeamId
        andalso JoinNum < 3
        andalso ((Power >= LimitPower andalso Lev < LimitLev) orelse (Power < LimitPower andalso Lev >= LimitLev))
        -> Team end),
    Fun3 = ets:fun2ms(fun(Team = #arena_team{is_sign = IsSign, join_num = JoinNum, id = IdT, team_limit_power = LimitPower, team_limit_lev = LimitLev})
        when  IsSign == ?false
        andalso IdT =/= TeamId
        andalso JoinNum < 3
        andalso Power < LimitPower
        andalso Lev < LimitLev
        -> Team end),
    Fun4 = ets:fun2ms(fun(Team = #arena_team{is_sign = IsSign, join_num = JoinNum, id = IdT})
        when  IsSign == ?false
        andalso IdT =/= TeamId
        andalso JoinNum >= 3
        -> Team end),
    L1 = get_team_list(Fun1, 50),
    L2 = L1 ++ get_team_list(Fun2, 50 - length(L1)),
    L3 = L2 ++ get_team_list(Fun3, 50 - length(L2)),
    L3 ++ get_team_list(Fun4, 50 - length(L3)).
get_team_list(_Fun, Num) when Num =< 0 -> [];
get_team_list(Fun, Num) when Num > 0 ->
    case ets:select(arena_team_list, Fun, Num) of
        {MatchL = [_ | _], _} ->
            MatchL;
        _ ->
            []
    end.

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% @doc IFNO信息请求
info(Info) ->
    ?MODULE ! Info.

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

    %% 队伍列表
    d_ets_lib:new_d_ets(arena_team_list, "dets/arena_team_list.dets", #arena_team.id, set),
    d_ets_lib:load_dets_to_ets(arena_team_list, undefined),

    %% 队伍聊天列表 [{team_id, list()}]
    d_ets_lib:new_d_ets(arena_team_msg, "dets/arena_team_msg.dets", 1, set),

    %% 队伍战报列表 [{team_id, list()}]
    d_ets_lib:new_d_ets(arena_team_log, "dets/arena_team_log.dets", 1, set),
    d_ets_lib:load_dets_to_ets(arena_team_log, undefined),

    %% 角色队伍索引:保存角色所在队伍id
    d_ets_lib:new_ets(arena_role_team, 1, set),

    %% 队伍进程关联{team_id, team_pid}
    ets:new(arena_team_pid, [set, named_table, public, {keypos, 1}]),

    %% 角色被邀请入队
    d_ets_lib:new_d_ets(arena_team_invite, "dets/arena_team_invite.dets", 1, set),

    %% 角色申请过的队伍
    d_ets_lib:new_d_ets(arena_team_join, "dets/arena_team_join.dets", 1, set),

    do_init(),

    NextId = sys_env:get(arena_team_next_id, 1),
    State = #state{next_id = NextId, srv_id = sys_env:get(server_id)},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ets:to_dets(arena_team_invite, arena_team_invite),
    ets:to_dets(arena_team_join, arena_team_join),
    ets:to_dets(arena_team_msg, arena_team_msg),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 初始化队伍
do_init() ->
    Fun = fun(Team = #arena_team{team_name = Name}, Acc) ->
        {ok, _Pid} = arena_team:start_link(Team),
        [Name | Acc]
    end,
    NameList = dets:foldl(Fun, [], arena_team_list),
    put(arena_team_list_name, NameList),
    self() ! {save_list_name, NameList}.
%%    Fun = fun(Team) ->
%%        {ok, _Pid} = arena_team:start_link(Team),
%%        continue
%%    end,
%%    dets:traverse(arena_team_list, Fun).

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;
%% 创建队伍
do_handle_call({creat, Team = #arena_team{creat_id = RoleId, team_name = Name}}, _From, State = #state{next_id = NextId, srv_id = SrvId}) ->
    case arena_team_db:get_role_team_id(RoleId) of
        TeamId when TeamId =/= {0, <<>>}->
            {reply, {false, ?T("已存在队伍")}, State};
        _ ->
            TnameStr = list_to_binary(string:to_upper(binary_to_list(Name))),
            case get({team_name, TnameStr}) of
                undefined ->
                    Tid = {NextId, SrvId},
                    NewTeam = Team#arena_team{id = Tid},
                    case arena_team:start_link(NewTeam) of
                        {ok, TeamPid} ->
                            put({team_name, TnameStr}, ?true),
                            arena_team_mgr:cluster_info(all, ?MODULE, info, [{save_name, Name}]),
                            NNextId = NextId + 1,
                            sys_env:save(arena_team_next_id, NNextId),
                            {reply, {ok, TeamPid, Tid}, State#state{next_id = NNextId}};
                        Err ->
                            ?ERR("创建队伍时启动失败:~w", [Err]),
                            {reply, {false, ?T("队伍创建失败")}, State}
                    end;
                _ ->
                    {reply, {false, ?T("已经存在同名的队伍")}, State}
            end
    end;
do_handle_call({creat, Team}, _From, State = #state{next_id = NextId, srv_id = SrvId}) ->
    ?ERR("创建队伍时启动失败:~w", [Team]),
    {reply, {false, ?T("队伍创建失败")}, State};

%% 创建队伍
do_handle_call({rename, Name, OldName}, _From, State) ->
    TnameStr = list_to_binary(string:to_upper(binary_to_list(Name))),
    case get({team_name, TnameStr}) of
        undefined ->
            OldTnameStr = list_to_binary(string:to_upper(binary_to_list(OldName))),
            put({team_name, TnameStr}, ?true),
            erase({team_name, OldTnameStr}),
            arena_team_mgr:cluster_info(all, ?MODULE, info, [{save_name, Name, OldName}]),
            {reply, ok, State};
        _ ->
            {reply, {false, ?T("已经存在同名的队伍")}, State}
    end;
%% 检查玩家是是否可以加入队伍(写入ets由这里处理，预防异步问题)
do_handle_call({check_join, RoleId, TeamId, Type}, _From, State) ->
    case arena_team_db:get_role_team_id(RoleId) of
        TeamId ->
            {reply, {false, ?T("已在该队伍中")}, State};
        MyTeamId when MyTeamId =/= {0, <<>>} andalso Type == team_join_apply ->
            {reply, {false, ?T("该玩家已在队伍中")}, State};
        MyTeamId when MyTeamId =/= {0, <<>>} ->
            {reply, {false, ?T("您已经在队伍中")}, State};
        _ ->
            arena_team_db:update_ets(arena_role_team, {RoleId, TeamId}, ets),
            arena_team_db:update_ets(arena_team_invite, RoleId, del),
            {reply, ok, State}
    end;
do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 邀请入队处理
do_handle_info({team_invite, TeamId, TarRoleId}, State) ->
    case arena_team_db:get_role_team_id(TarRoleId) of
        TarTeamId when TarTeamId =/= {0, <<>>} ->
            skip;
        _ ->
            OldList = arena_team_db:get_team_invite(TarRoleId),
            {NewList, _} = list_util:split(50, [TeamId | lists:delete(TeamId, OldList)]),
            arena_team_db:update_ets(arena_team_invite, {TarRoleId, NewList}, ets),
            role_lib:cast(by_id, TarRoleId, {arena_team_member, apply_handle, [new_team_invite]})
    end,
    {noreply, State};

%% 拒绝入队处理
do_handle_info({del_team_invite, RoleId, TeamId}, State) ->
    OldList = arena_team_db:get_team_invite(RoleId),
    arena_team_db:update_ets(arena_team_invite, {RoleId, lists:delete(TeamId, OldList)}, ets),
    {noreply, State};

%% 开启次数定时器
do_handle_info(start_count_time, State) ->
    L =ets:tab2list(arena_team_pid),
    [Pid ! start_count_time||{_, Pid} <- L],
    {noreply, State};
%% 关闭次数定时器
do_handle_info(del_count_time, State) ->
    L =ets:tab2list(arena_team_pid),
    [Pid ! del_count_time||{_, Pid} <- L],
    {noreply, State};

%% 队伍退出处理
do_handle_info({team_quit, TeamId, TeamName}, State) ->
    arena_team_db:update_ets(arena_team_list, TeamId, del),
    ets:delete(arena_team_pid, TeamId),
    TnameStr = list_to_binary(string:to_upper(binary_to_list(TeamName))),
    erase({team_name, TnameStr}),
    arena_team_mgr:cluster_info(all, ?MODULE, info, [{save_name, del, TnameStr}]),
    ?DEBUG("队伍退出~w", [TeamId]),
    {noreply, State};

%% 队伍名同步处理
do_handle_info({save_name, del, DelName}, State) ->
    TnameStr = list_to_binary(string:to_upper(binary_to_list(DelName))),
    erase({team_name, TnameStr}),
    {noreply, State};
do_handle_info({save_name, TeamName, DelName}, State) ->
    TnameStr = list_to_binary(string:to_upper(binary_to_list(TeamName))),
    put({team_name, TnameStr}, true),

    TnameStr2 = list_to_binary(string:to_upper(binary_to_list(DelName))),
    erase({team_name, TnameStr2}),
    {noreply, State};
do_handle_info({save_name, TeamName}, State) ->
    TnameStr = list_to_binary(string:to_upper(binary_to_list(TeamName))),
    put({team_name, TnameStr}, true),
    {noreply, State};
do_handle_info({save_list_name, NameList}, State) ->
    [begin
         TnameStr = list_to_binary(string:to_upper(binary_to_list(TeamName))),
         put({team_name, TnameStr}, true)
     end || TeamName <- NameList],
    {noreply, State};
%% 主服连接成功 同步
do_handle_info(cluster_main, State) ->
    ?INFO("主服连接成功 同步队伍名"),
    case get(arena_team_list_name) of
        NameList = [_ | _] -> arena_team_mgr:cluster_info(all, ?MODULE, info, [{save_list_name, NameList}]);
        _ -> ok
    end,
    {noreply, State};

%% 关闭所有的队伍进程
do_handle_info(close_all_team, State) ->
    ?INFO("大厅正在关闭所有队伍"),
    L =ets:tab2list(arena_team_pid),
    [Pid ! {stop, normal}||{_, Pid}<-L],

    ets:delete_all_objects(arena_team_pid),

    ets:delete_all_objects(arena_team_list),
    dets:delete_all_objects(arena_team_list),

    ets:delete_all_objects(arena_team_msg),
    dets:delete_all_objects(arena_team_msg),

    ets:delete_all_objects(arena_team_invite),
    dets:delete_all_objects(arena_team_invite),

    ets:delete_all_objects(arena_team_join),
    dets:delete_all_objects(arena_team_join),

%%    arena_team_db:update_ets(arena_team_list, TeamId, del),
%%    TnameStr = list_to_binary(string:to_upper(binary_to_list(TeamName))),
%%    erase({team_name, TnameStr}),
%%    ?DEBUG("队伍退出~w", [TeamId]),
    {noreply, State};

%% 队伍进程异常处理
do_handle_info({'EXIT', Pid, Reason}, State) when Reason =/= normal ->
    ?ERR("收到队伍异常退出信息:~w", [Reason]),
    case arena_team_db:get_team_by_pid(Pid) of
        {ok, Team = #arena_team{team_name = Tname}} ->
            ?ERR("收到队伍[~ts]异常退出信息:~w", [Tname, Reason]),
            case arena_team:start_link(Team) of
                {ok, _Tpid} -> ok;
                _Err -> ?ERR("重启队伍[~ts]失败:~w", [Tname, _Err])
            end;
        _Err ->
            ?ERR("接收到队伍异常退出信息 不能重启, 原因:~w 队伍:~w", [Reason, _Err])
    end,
    {noreply, State};

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;

do_handle_info(_Info, State) ->
    ?DEBUG("队伍未处理的消息~w", [_Info]),
    {noreply, State}.
