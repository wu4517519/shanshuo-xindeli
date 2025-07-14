%%----------------------------------------------------
%% 矿战
%%
%% @author 
%%----------------------------------------------------
-module(adventure_mine_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    do_init/0
    ,send_info/3
    ,send_call/3
    ,sync_role/1
    ,merge_reward_srv/1
    ,close_reward/0
    ,move_to_new_main/1
    ,make_dirty/0
]).
-record(state, {}).
-include("common.hrl").
-include("adventure_mine.hrl").
-include("cluster_dynamic_group.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("var.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%%  server_type的几种类型以及转换:
%%  none 只有在新开服或首次玩法开启的时候存在
%%  local 本服模式，若none初始化的时候还没有开跨服，则以本地的数据来开启玩法
%%  cluster  跨服模式
%%  pre_cluster 由本服模式转换为跨服模式，在本次结束前仍然维持为本服状态
%%  change_cluster  跨服分组变化，下次冒险重置则用新的跨服
%%  ready_cluster  由none首次开启到跨服的状态，这时候是与主服连接上了
%% 跨服缓存变量
-define(adventure_mine_info_env, adventure_mine_info).
-define(adventure_mine_info_env_def_val, #{is_main => ?false, status => ?false, start_time => 0, end_time => 0, server_type => none, is_upload => ?false}).

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

%% 状态
env_info() ->
    sys_env:get(?adventure_mine_info_env, ?adventure_mine_info_env_def_val).

%% @doc 保存信息
save_env_info(Val) ->
    sys_env:save(?adventure_mine_info_env, Val).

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

    d_ets_lib:new_d_ets(adventure_mine_floor, "dets/adventure_mine_floor.dets", #adventure_mine_floor.id, set),
    d_ets_lib:load_dets_to_ets(adventure_mine_floor, undefined),

    d_ets_lib:new_d_ets(adventure_mine_role, "dets/adventure_mine_role.dets", #adventure_mine_role.id, set),
    d_ets_lib:load_dets_to_ets(adventure_mine_role, undefined),

    d_ets_lib:new_d_ets(adventure_mine_role_bak, "dets/adventure_mine_role_bak.dets", #adventure_mine_role.id, set),
    d_ets_lib:load_dets_to_ets(adventure_mine_role_bak, undefined),

    d_ets_lib:new_d_ets(adventure_mine_group, "dets/adventure_mine_group.dets", #adventure_mine_group.group_id, set),
    d_ets_lib:load_dets_to_ets(adventure_mine_group, undefined),

    d_ets_lib:new_d_ets(adventure_mine_owned, "dets/adventure_mine_owned.dets", #adventure_mine_owned.id, set),
    d_ets_lib:load_dets_to_ets(adventure_mine_owned, undefined),

    %% d_ets_lib:new_d_ets(adventure_mine_role_log, "dets/adventure_mine_role_log.dets", #adventure_mine_role_log.id, set),
    %% d_ets_lib:load_dets_to_ets(adventure_mine_role_log, undefined),

    d_ets_lib:new_d_ets(adventure_mine_group_hook, "dets/adventure_mine_group_hook.dets", #adventure_mine_group_hook.group_id, set),
    d_ets_lib:load_dets_to_ets(adventure_mine_group_hook, undefined),

    d_ets_lib:new_d_ets(adventure_mine_floor_max, "dets/adventure_mine_floor_max.dets", 1, set),  %% 记录角色的冒险最大探险层
    d_ets_lib:load_dets_to_ets(adventure_mine_floor_max, undefined),

    ets:new(adventure_mine_fight_lock, [set, named_table, public, {keypos, #adventure_mine_fight_lock.id}]),
    ets:new(adventure_mine_zone, [set, named_table, public, {keypos, 1}]),

    do_init(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

do_init() ->
    case env_info() of
        #{server_type := none} ->
            %% L = load(),
            %% ets:insert(adventure_mine_role_bak, L),
            %% util:set_timer(first_init_timer, ?minu_s(10), reset),
            ok;
        _ ->
            Fun = fun(#adventure_mine_group{group_id = GroupId}, Acc) ->
                    adventure_mine_zone:start_link(GroupId),
                    max(GroupId, Acc)
                end,
            ets:foldl(Fun, 0, adventure_mine_group)
    end.

do_reset() ->
    Maps = env_info(),
    SrvList0 = maps:get(srv_list, Maps, []),
    SrvFullId = sys_lib:srv_full_id(),
    SrvList = SrvFullId ++ SrvList0,

    L = ets:tab2list(adventure_mine_role),
    Time = date:unixtime() - ?day_s(3),  %% 三天内登陆的就保留数据
    L1 = [R || R = #adventure_mine_role{id = {_, SrvId}, login_time = LoginTime} <- L, LoginTime >= Time, lists:member(SrvId, SrvList)],
    L2 = lists:reverse(lists:keysort(#adventure_mine_role.max_power, L1)),
    {GroupL, NewRL} =
        case L2 of
            [] ->
                {new_group(10, []), []};
            _ ->
                calc_group(L2, 1, [], [])
        end,

    %% 先清除老数据（防止中途有人忽然插入的操作）
    d_ets_lib:clear_d_ets(adventure_mine_role),
    d_ets_lib:clear_d_ets(adventure_mine_group),

    d_ets_lib:save_d_ets(adventure_mine_role, NewRL),
    d_ets_lib:save_d_ets(adventure_mine_group, GroupL),

    ok.

new_group(0, GroupL) ->
    GroupL;
new_group(GroupId, GroupL) ->
    NewGroup = #adventure_mine_group{group_id = GroupId},
    init_group(GroupId),
    new_group(GroupId - 1, [NewGroup | GroupL]).

calc_group([], _GroupId, GroupL, NewRL) ->
    {GroupL, NewRL};
calc_group(RL, GroupId, GroupL, NewRL) ->
    {RL1, RL2} = list_util:split(adventure_mine_data:get_const(max_grouping), RL),
    case length(RL1) < adventure_mine_data:get_const(merge_grouping) andalso GroupId > 1 andalso GroupL =/= [] of  %% 保证一定要有一组才能合并到上一组
        true ->
            [LastGroup = #adventure_mine_group{group_id = LastGroupId, num = LastNum, power = LastAvgPower, list = LastRIdL1} | _] = GroupL,
            {RIdL1, NewRL1, Num, AllPower} = role_group_data(RL1, [], [], LastGroupId, 0, 0),
            NewAvgPower = util:round((LastAvgPower * LastNum + AllPower) / (LastNum + Num)),
            NewGroup = LastGroup#adventure_mine_group{num = LastNum + Num, power = NewAvgPower, list =  RIdL1 ++ LastRIdL1},
            NGroupL = lists:keystore(LastGroupId, #adventure_mine_group.group_id, GroupL, NewGroup),
            ?INFO("矿战最后一组分组，合并到前一组 ~w", [{LastGroupId, RIdL1, Num, AllPower}]),
            calc_group(RL2, LastGroupId + 1, NGroupL, NewRL1 ++ NewRL);
        _ ->
            {RIdL1, NewRL1, Num, AllPower} = role_group_data(RL1, [], [], GroupId, 0, 0),
            AvgPower = util:round(AllPower / max(1, Num)),
            NewGroup = #adventure_mine_group{group_id = GroupId, num = Num, power = AvgPower, list = RIdL1},
            init_group(GroupId),
            calc_group(RL2, GroupId + 1, [NewGroup | GroupL], NewRL1 ++ NewRL)
    end.

%% 整合分组数据
role_group_data([], RoleIdL, NewRL, _GroupId, Num, AllPower) ->
    {RoleIdL, NewRL, Num, AllPower};
role_group_data([R = #adventure_mine_role{id = RoleId, max_power = Power} | Other], RoleIdL, L, GroupId, Num, AllPower) ->
    NewR = R#adventure_mine_role{group_id = GroupId},
    NewRoleIdL = [RoleId | RoleIdL],
    role_group_data(Other, NewRoleIdL, [NewR | L], GroupId, Num + 1, AllPower + Power).

init_group(GroupId) ->
    FloorIds = adventure_mine_data:floor_list(),
    FloorList = init_floor(FloorIds, GroupId, []),
    d_ets_lib:save_d_ets(adventure_mine_floor, FloorList),
    adventure_mine_zone:start_link(GroupId),
    ok.

%% 初始化同一组内的所有层数
init_floor([], _GroupId, FloorList) ->
    FloorList;
init_floor([Floor | Other], GroupId, FloorList) ->
    MineIds = adventure_mine_data:get_floor_mine(Floor),
    MineHoleList = init_mine(MineIds, [], []),
    NewMineFloor = #adventure_mine_floor{id = {GroupId, Floor}, list = MineHoleList},
    init_floor(Other, GroupId, [NewMineFloor | FloorList]).

%% 初始化同一层的所有矿脉
init_mine([], _, MineHoleList) ->
    MineHoleList;
init_mine([MineId | Other], UsedRoomIds, MineHoleList) ->
    case adventure_mine_data:get_mine_hole(MineId) of
        {RoomList, RobotIds, LevList, RobotName} ->
            RoomId =
                case RoomList -- UsedRoomIds of
                    NRoomList = [_ | _] ->
                        util:rand_list(NRoomList);
                    _ ->  %% 居然格子都被占用了,那随机一个没用过的格子
                        AllRoomIds = lists:seq(1, 25),
                        RestRoomIds = AllRoomIds -- UsedRoomIds,
                        util:rand_list(RestRoomIds)
                end,
            {RobotId, _} = util:rand_list(RobotIds, 2),
            FaceId = util:rand_list(sky_ladder_data:get_const(robot_head)),
            {Lev0, Lev1, Lev2} = util:rand_list(LevList),
            AddLev = util:rand(Lev2, Lev1),
            Lev = Lev0 + AddLev,
            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
            Role = Role0#role{lev = Lev},
            case catch robot:get(Role, RobotId, #{}) of
                #{partners := Partners}  ->
                    Power = lists:sum([PowerT ||#partner{power = PowerT} <- Partners]),
                    Defense = [#adventure_mine_pos{pos = PId, id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT } || #partner{id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT} <- Partners],
                    NewMineHole = #adventure_mine_hole{room_id = RoomId, name = RobotName, lev = Lev, face = FaceId, mine_id = MineId, power = Power, robot_id = RobotId, defense = Defense},
                    init_mine(Other, [RoomId | UsedRoomIds], [NewMineHole | MineHoleList]);
                _ERR ->
                    ?ERR("生成机器人出错 ~w", [_ERR]),
                    init_mine(Other, UsedRoomIds, MineHoleList)
            end;
        _ ->
            init_mine(Other, UsedRoomIds, MineHoleList)
    end.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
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
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    %% d_ets_lib:save(adventure_mine_floor),
    %% d_ets_lib:save(adventure_mine_role),
    %% d_ets_lib:save(adventure_mine_role_bak),
    %% d_ets_lib:save(adventure_mine_group),
    %% d_ets_lib:save(adventure_mine_owned),
    %% d_ets_lib:save(adventure_mine_role_log),
    %% d_ets_lib:save(adventure_mine_group_hook),
    %% d_ets_lib:save(adventure_mine_floor_max),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {reply, {false, ?T("执行错误")}, State}
    end;
do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            {noreply, State}
    end;
%% 增加日志
do_handle_info({add_log, RoleId, LogData = #adventure_mine_log{rid = {_, BSrvId}, replay_id = NReplayId, ret = Ret}}, State) ->
    OldLog = #adventure_mine_role_log{logs = Logs} = adventure_mine_lib:get_log(RoleId),
    cluster_lib:cast(BSrvId, combat_replay_mgr, acc_replay_reference, [NReplayId]),
    {NewLogs, DelLogs} = list_util:split(20, [LogData | Logs]),
    [cluster_lib:cast(BSrvId0, combat_replay_mgr, dec_replay_reference, [ReplayId]) || #adventure_mine_log{rid = {_, BSrvId0}, replay_id = ReplayId} <- DelLogs],
    d_ets_lib:save_ets(adventure_mine_role_log, OldLog#adventure_mine_role_log{logs = NewLogs}),
    case Ret of
        2 ->
            var:acc_role_var(RoleId, other, ?var_role_var_adventure_mine_def, 0),
            notice_below:send(RoleId, mine_defeat);
        _ -> skip
    end,
    role:pack_send(RoleId, 20657, {1}),
    {noreply, State};
%% 修改防守日志状态
do_handle_info({change_log, RoleId, ReplayId}, State) ->
    OldLog = #adventure_mine_role_log{logs = Logs} = adventure_mine_lib:get_log(RoleId),
    case lists:keyfind(ReplayId, #adventure_mine_log.replay_id, Logs) of
        LogData = #adventure_mine_log{} ->
            NewLogData = LogData#adventure_mine_log{ret = 3},
            NewLogs = lists:keystore(ReplayId, #adventure_mine_log.replay_id, Logs, NewLogData),
            d_ets_lib:save_ets(adventure_mine_role_log, OldLog#adventure_mine_role_log{logs = NewLogs});
        _ ->
            skip
    end,
    {noreply, State};
%% 发放奖励
do_handle_info(reward, State) ->
    ?INFO("矿战结算"),
    Pids = ets:tab2list(adventure_mine_zone),
    [Pid ! {stop, normal}||{_, Pid}<- Pids],
    ets:delete_all_objects(adventure_mine_zone),
    GroupHook = ets:tab2list(adventure_mine_group_hook),
    do_reward(GroupHook),

    d_ets_lib:clear_d_ets(adventure_mine_floor),
    d_ets_lib:clear_d_ets(adventure_mine_group),
    d_ets_lib:clear_d_ets(adventure_mine_owned),
    d_ets_lib:clear_d_ets(adventure_mine_group_hook),
    ets:delete_all_objects(adventure_mine_fight_lock),
    util:set_timer(first_init_timer, ?minu_s(7), reset),
    info(del_overdue_log),

    Info = env_info(),
    save_env_info(Info#{status => ?false}),

    {noreply, State};
%% 重置矿战
do_handle_info(reset, State) ->
    ?INFO("冒险矿战开始重置"),
    case env_info() of
        Info = #{status := ?true} ->
            ?INFO("冒险矿战重置时已经开启了 ~w", [Info]),
            skip;
        Info = #{server_type := none} ->
            ets:insert(adventure_mine_role, ets:tab2list(adventure_mine_role_bak)),
            NewInfo = Info#{server_type => local, status => ?true},
            save_env_info(NewInfo),
            ?INFO("1冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
            do_reset();
        Info = #{server_type := local} ->  %% 假如还是没有开启跨服，则继续本地模式
            save_env_info(Info#{status => ?true}),
            ?INFO("2冒险矿战重置前 ~w", [Info]),
            do_reset();
        Info = #{server_type := ready_cluster, is_main := ?true} ->  %% 待跨服状态
            {MainSrvId, AllSrvList} = get_cluster_group(),
            NewInfo = Info#{server_type => cluster, main_id => MainSrvId, srv_list => AllSrvList, status => ?true},
            save_env_info(NewInfo),
            ?INFO("3冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
            do_reset();
        Info = #{server_type := ready_cluster} ->  %% 待跨服状态
            {MainSrvId, AllSrvList} = get_cluster_group(),
            NewInfo = Info#{server_type => cluster, main_id => MainSrvId, srv_list => AllSrvList, status => ?true},
            save_env_info(NewInfo),
            ?INFO("4冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
            skip;
        Info = #{server_type := cluster, is_main := ?true} ->
            save_env_info(Info#{status => ?true}),
            ?INFO("5冒险矿战重置前 ~w", [Info]),
            do_reset();
        Info = #{server_type := change_cluster} ->
            {MainSrvId, AllSrvList} = get_cluster_group(),
            IsMain = util:if_true(cluster_dynamic_group:is_main(?cluster_group_type_normal), ?true, ?false),
            NewInfo = Info#{server_type => cluster, is_main => IsMain, main_id => MainSrvId, srv_list => AllSrvList, status => ?true},
            save_env_info(NewInfo),
            case IsMain =:= ?true of
                true ->
                    ?INFO("6冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
                    do_reset();
                _ ->
                    ?INFO("7冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
                    skip
            end;
        Info = #{server_type := pre_cluster} ->
            {MainSrvId, AllSrvList} = get_cluster_group(),
            IsMain = util:if_true(cluster_dynamic_group:is_main(?cluster_group_type_normal), ?true, ?false),
            NewInfo = Info#{server_type => cluster, is_main => IsMain, main_id => MainSrvId, srv_list => AllSrvList, status => ?true},
            save_env_info(NewInfo),
            case IsMain =:= ?true of
                true ->
                    ?INFO("8冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
                    do_reset();
                _ ->
                    ?INFO("9冒险矿战重置前 ~w 重置后 ~w", [Info, NewInfo]),
                    skip
            end;
        Info ->
            save_env_info(Info#{status => ?true}),
            ?INFO("10冒险矿战重置前 ~w", [Info]),
            skip
    end,
    {noreply, State};
%% 连接上主服了
do_handle_info(cluster_main, State) ->
    IsMain = util:if_true(cluster_dynamic_group:is_main(?cluster_group_type_normal), ?true, ?false),
    case env_info() of
        Info = #{server_type := none} when IsMain == ?true ->  %% 尚未开启，且该服是主服
            ets:insert(adventure_mine_role, ets:tab2list(adventure_mine_role_bak)),
            NewInfo = Info#{server_type => ready_cluster, is_main => IsMain},
            save_env_info(NewInfo),
            ?INFO("1冒险矿战连接前 ~w 连接后 ~w", [Info, NewInfo]),
            ok;
        Info = #{server_type := none} ->  %% 尚未开启，则可以直接上传数据到主服
            NewInfo = Info#{server_type => ready_cluster, is_main => IsMain},
            save_env_info(NewInfo),
            info(re_sync_robot_to_main_zone),
            ?INFO("2冒险矿战连接前 ~w 连接后 ~w", [Info, NewInfo]),
            ok;
        Info = #{server_type := local} -> %% 假如是开启了本地模式，则等待下一次重置的时候进入跨服
            NewInfo = Info#{server_type => pre_cluster, is_main => IsMain},
            save_env_info(NewInfo),
            info(re_sync_robot_to_main_zone),
            ?INFO("3冒险矿战连接前 ~w 连接后 ~w", [Info, NewInfo]),
            ok;
        _Info ->   %% 其他情况，则先不用处理
            ?INFO("4冒险矿战连接前 ~w", [_Info]),
            ok
    end,
    {noreply, State};
%% 跨服状态改变
do_handle_info(cluster_change, State) ->
    IsMain = util:if_true(cluster_dynamic_group:is_main(?cluster_group_type_normal), ?true, ?false),
    case env_info() of
        Info = #{server_type := local} -> %% 假如是开启了本地模式，则等待下一次重置的时候进入跨服
            NewInfo = Info#{server_type => pre_cluster, is_main => IsMain},
            save_env_info(NewInfo),
            ?INFO("1冒险矿战跨服变更前 ~w 变更后 ~w", [Info, NewInfo]),
            ok;
        Info = #{server_type := cluster} ->
            NewInfo = Info#{server_type => change_cluster}, %% 则是更改了跨服的字段，下次重新同步
            save_env_info(NewInfo),
            ?INFO("2冒险矿战跨服变更前 ~w 变更后 ~w", [Info, NewInfo]),
            ok;
        Info = #{server_type := none} ->  %% 首次连上跨服之类的情况，导致还没到初始化
            NewInfo = Info#{server_type => pre_cluster, is_main => IsMain}, %% 则是更改了跨服的字段，下次重新同步
            save_env_info(NewInfo),
            ?INFO("4冒险矿战跨服变更前 ~w 变更后 ~w", [Info, NewInfo]),
            ok;
        _Info ->   %% 其他情况，则先不用处理
            ?INFO("3冒险矿战跨服变更前 ~w", [_Info]),
            ok
    end,
    {noreply, State};
%% 查询开启状态
do_handle_info(check_is_open, State) ->
    case env_info() of
        #{status := ?true} ->
            skip;
        Info = #{server_type := change_cluster, main_id := MainSrvId} ->
            SrvId = sys_env:get(server_id),
            case MainSrvId == SrvId of
                true ->
                    ?INFO("该服务器没有开启矿战 ~w", [Info]),
                    info(reset),
                    ok;
                _ ->
                    case adventure_mine_lib:cluster_get_adventure_mine_floor_cli(1, 10) of
                        {ok, _} ->
                            ?INFO("该服务器居然刚好能开矿战 ~w", [Info]),
                            skip;
                        _ ->
                            ?INFO("该服务器没有开启矿战2 ~w", [Info]),
                            info(reset),
                            ok
                    end
            end;
        _Info ->
            skip
    end,
    {noreply, State};
%% 跨服重新分布的时候，上传玩家机器人数据到主服
do_handle_info(re_sync_robot_to_main_zone, State) ->
    ?INFO("开始同步矿战机器人数据到主服"),
    Time = date:unixtime() - ?day_s(3),  %% 三天内登陆的才上传数据
    L = ets:select(adventure_mine_role_bak, ets:fun2ms(fun(R = #adventure_mine_role{login_time = LoginTime}) when LoginTime >= Time -> R end)),
    put(adventure_mine_role_bak, L),
    erlang:send_after(util:rand(1, 180), self(), sync_robot_to_main_zone),
    {noreply, State};
do_handle_info(sync_robot_to_main_zone, State) ->
    case get(adventure_mine_role_bak) of
        [PushRole = #adventure_mine_role{} | L] ->
            {AddPushRole, NextL} = list_util:split(20, L),
            cluster_dynamic_group:cast_main(?cluster_group_type_normal, ?MODULE, info, [{main_zone_update_robot, [PushRole | AddPushRole]}]),
            put(adventure_mine_role_bak, NextL),
            erlang:send_after(util:rand(100, 280), self(), sync_robot_to_main_zone);
        _ ->
            ok
    end,
    {noreply, State};
%% 主服更新数据
do_handle_info({main_zone_update_robot, PushList = [#adventure_mine_role{} | _]}, State) ->
    Fun = fun(PushRole = #adventure_mine_role{id = RoleId}) ->
            case ets:lookup(adventure_mine_role, RoleId) of
                [#adventure_mine_role{group_id = GroupId}] ->  %% 保持原来的分组，防止在活动期间出现跨服重组的情况
                    d_ets_lib:save_d_ets(adventure_mine_role, PushRole#adventure_mine_role{group_id = GroupId});
                _ ->
                    d_ets_lib:save_d_ets(adventure_mine_role, PushRole)
            end
        end,
    lists:foreach(Fun, PushList),
    {noreply, State};
do_handle_info({update_main_robot, PushRole = #adventure_mine_role{id = RoleId, max_power = MaxPower, login_time = LoginTime}}, State) ->
    case ets:member(adventure_mine_role, RoleId) of
        true ->
            L = [{#adventure_mine_role.max_power, MaxPower}, {#adventure_mine_role.login_time, LoginTime}],
            ets:update_element(adventure_mine_role, RoleId, L);
        _ ->
            L = ets:tab2list(adventure_mine_group),
            case to_match(L, MaxPower) of
                Group = #adventure_mine_group{group_id = GroupId, num = Num, power = AvgPower, list = List} ->
                    NewPushRole = PushRole#adventure_mine_role{group_id = GroupId},
                    d_ets_lib:save_d_ets(adventure_mine_role, NewPushRole),
                    NewAvgPower = util:round((AvgPower * Num + MaxPower) / (Num + 1)),
                    NewGroup = Group#adventure_mine_group{num = Num + 1, power = NewAvgPower, list = [RoleId | List]},
                    d_ets_lib:save_d_ets(adventure_mine_group, NewGroup);
                _ ->
                    case util:rand_list(L) of
                        undefined -> %% 重置期间进入的
                            d_ets_lib:save_d_ets(adventure_mine_role, PushRole);
                        Group = #adventure_mine_group{group_id = GroupId, num = Num, power = AvgPower, list = List} ->
                            NewPushRole = PushRole#adventure_mine_role{group_id = GroupId},
                            d_ets_lib:save_d_ets(adventure_mine_role, NewPushRole),
                            NewAvgPower = util:round((AvgPower * Num + MaxPower) / (Num + 1)),
                            NewGroup = Group#adventure_mine_group{num = Num + 1, power = NewAvgPower, list = [RoleId | List]},
                            d_ets_lib:save_d_ets(adventure_mine_group, NewGroup);
                        _ERR ->
                            ?ERR("还有其他情况 ~w", [_ERR]),
                            skip
                    end
            end
    end,
    {noreply, State};
do_handle_info(del_overdue_log, State) ->
    Fun = fun(#adventure_mine_role_log{id = RoleId, logs = Logs}, Acc) ->
            [cluster_lib:cast(BSrvId, combat_replay_mgr, dec_replay_reference, [Temp]) || #adventure_mine_log{replay_id = Temp, rid = {_, BSrvId}} <- Logs],
            var:update_role_var_list(RoleId, other, [{del, ?var_role_var_adventure_mine_def}]),
            Acc;
        (_, Acc) ->
            Acc
    end,
    ets:foldl(Fun, [], adventure_mine_role_log),
    dets:delete_all_objects(adventure_mine_role_log),
    ets:delete_all_objects(adventure_mine_role_log),
    {noreply, State};
do_handle_info({close_reward}, State) ->
    ?INFO("收到通知，处理的结算", []),
    case sys_env:get(close_reward) of 
        undefined ->
            Pids = ets:tab2list(adventure_mine_zone),
            ?INFO("收到通知，处理的结算 需处理:~w", [Pids]),
            [Pid ! {close_reward}||{_, Pid}<- Pids],
            sys_env:save(close_reward, true);
        _ -> 
            skip 
    end,
    {noreply, State};
%% 主服收到合服通知,各分组处理特定服务器ID的提前结算
do_handle_info({merge_reward_srv, SrvIds}, State) ->
    ?INFO("主服收到通知，处理~w的结算", [SrvIds]),
    Pids = ets:tab2list(adventure_mine_zone),
    [Pid ! {advance_reward_srv, SrvIds}||{_, Pid}<- Pids],
    Info = env_info(),
    SrvList0 = maps:get(srv_list, Info, []),
    NewSrvList = SrvList0 -- SrvIds,
    NewInfo = Info#{srv_list => NewSrvList},
    save_env_info(NewInfo),
    {noreply, State};
%% 数据迁移到新主服的地方
do_handle_info({move_to_new_main, NewMainSrvId, NewSrvList}, State) ->
    ?INFO("矿战数据迁移到新主服 ~w", [NewMainSrvId]),
    Pids = ets:tab2list(adventure_mine_zone),
    [Pid ! {stop, normal}||{_, Pid}<- Pids],
    ets:delete_all_objects(adventure_mine_zone),
    move_ets_to_new_main(adventure_mine_floor, NewMainSrvId),
    move_ets_to_new_main(adventure_mine_group, NewMainSrvId),
    move_ets_to_new_main(adventure_mine_owned, NewMainSrvId),
    move_ets_to_new_main(adventure_mine_group_hook, NewMainSrvId),
    move_ets_to_new_main(adventure_mine_role, NewMainSrvId),
    cluster_lib:cast(NewMainSrvId, ?MODULE, info, [{merge_move_finish, NewMainSrvId, NewSrvList}]),
    {noreply, State};
do_handle_info({merge_move_finish, MainSrvId, AllSrvList}, State) ->
    ?INFO("矿战数据迁移完成，进行进程初始化"),
    Info = env_info(),
    NewInfo = Info#{status => ?true, is_main => ?true, main_id => MainSrvId, srv_list => AllSrvList},
    save_env_info(NewInfo),
    do_init(),
    [cluster_lib:cast(SrvIdT, ?MODULE, info, [{sync_cluster_info, MainSrvId, AllSrvList}]) || SrvIdT <- AllSrvList],
    ?INFO("矿战迁移前~w 迁移后~w", [Info, NewInfo]),
    {noreply, State};
do_handle_info({sync_cluster_info, MainSrvId, AllSrvList}, State) ->  %% 同步新的主服ID
    case env_info() of
        Info = #{server_type := cluster} ->
            NewInfo = Info#{main_id => MainSrvId, srv_list => AllSrvList},
            ?INFO("矿战子服迁移前~w 迁移后~w", [Info, NewInfo]),
            save_env_info(NewInfo);
        _INFO ->
            ?INFO("状态不满足，不做改变~w", [_INFO])
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

%% 新进入的玩家筛选
to_match([], _MaxPower) ->
    undefined;
to_match([Group = #adventure_mine_group{power = 0} | _Other], _MaxPower) ->  %% 首个登陆进的玩家
    Group;
to_match([Group = #adventure_mine_group{power = AvgPower, num = Num} | Other], MaxPower) ->  %% 首个登陆进的玩家
    MaxAvgPower = AvgPower * ((1000 + adventure_mine_data:get_const(combat_limit)) / 1000),
    MinAvgPower = AvgPower * ((1000 - adventure_mine_data:get_const(combat_limit)) / 1000),
    case Num =< adventure_mine_data:get_const(max_grouping) + adventure_mine_data:get_const(max_insert) andalso MaxPower >= MinAvgPower andalso MaxPower =< MaxAvgPower of
        true ->
            Group;
        _ ->
            to_match(Other, MaxPower)
    end.

%% 根据矿战开启状况，向不同结点发送请求
send_info(M, F, A) ->
    case env_info() of
        #{server_type := cluster, main_id := MainSrvId} ->
            cluster_lib:cast(MainSrvId, M, F, A);
        #{server_type := change_cluster, main_id := MainSrvId} ->
            cluster_lib:cast(MainSrvId, M, F, A);
        #{server_type := local} ->
                catch apply(M, F, A);
        #{server_type := pre_cluster} ->
                catch apply(M, F, A);
        _ ->
            {false, ?T("矿战没有开启")}
    end.
send_call(M, F, A) ->
    case env_info() of
        #{server_type := cluster, main_id := MainSrvId} ->
            cluster_lib:call(MainSrvId, M, F, A);
        #{server_type := change_cluster, main_id := MainSrvId} ->
            cluster_lib:call(MainSrvId, M, F, A);
        #{server_type := local} ->
                catch apply(M, F, A);
        #{server_type := pre_cluster} ->
                catch apply(M, F, A);
        _ ->
            {false, ?T("矿战没有开启")}
    end.

do_reward([]) ->
    ok;
do_reward([#adventure_mine_group_hook{list = HookList} | Other]) ->
    do_hook_reward(HookList),
    do_reward(Other).

do_hook_reward([]) ->
    ok;
do_hook_reward([#adventure_mine_hook{id = {Floor, _}, role_id = RoleId, acc_hook_items = AccHookItems} | Other]) ->
    case AccHookItems of
        [_ | _] ->
            mail:send(RoleId, {?T("矿脉收益结算"), color:msg(?T("尊敬的冒险者，冒险矿战已经结算，您在~ts层的矿脉的收益为:"), [{green, Floor}]), items, AccHookItems, ?LS("矿战玩法")}),
            do_hook_reward(Other);
        _ ->
            do_hook_reward(Other)
    end.

%% 加载本服所有等级符合条件的玩家数据
%% @doc 加载数据
load() ->
    MinLev = adventure_data:get_const(open_lev),
    LimitTime = date:unixtime() - ?day_s(3),
    case db:get_all("select rid, srv_id, max_power, login_time from role where lev >= ? and (logout_time > ? or login_time > ?) ", [MinLev, LimitTime, LimitTime], 60000) of
        {ok, L} -> do_load(L, []);
        _ -> []
    end.
do_load([], L) -> L;
do_load([[Rid, SrvId, MaxPower, LoginTime] | T], L) ->
    R = #adventure_mine_role{id = {Rid, SrvId}, max_power = MaxPower, login_time = LoginTime},
    do_load(T, [R | L]).

%% 获取当前的跨服分组
get_cluster_group() ->
    case cluster_dynamic_group:get_group(?cluster_group_type_normal) of
        {true, #cluster_dynamic_local_group{main = MainSrvId, list = AllSrvList}} ->
            FullIds = lists:flatten([srv_full_id(SrvIdT) || SrvIdT  <- AllSrvList]),
            {MainSrvId, FullIds};
        _ ->
            LocalSrvId = sys_env:get(server_id),
            ?ERR("~w在获取跨服分组是失败", [LocalSrvId]),
            {LocalSrvId, [LocalSrvId]}
    end.

srv_full_id(SrvId) ->
    case catch cluster_lib:call(SrvId, sys_lib, srv_full_id, []) of
        SrvList when is_list(SrvList) -> SrvList;
        _ -> [SrvId]
    end.

%% @doc 同步信息角色
-spec sync_role(#role{}) -> ok.
sync_role(#role{lev = Lev, id = RoleId, max_power = MaxPower}) ->
    %% case Lev >= adventure_data:get_const(open_lev) of
    %%     true ->
    %%         MineRole = #adventure_mine_role{id = RoleId, max_power = MaxPower, login_time = date:unixtime()},
    %%         ets:insert(adventure_mine_role_bak, MineRole),
    %%         send_info(?MODULE, info, [{update_main_robot, MineRole}]),
    %%         ok;
    %%     _ ->
    %%         ok
    %% end.
    ok.

%% 本服收到通知后，通知主服把该服的提前结算了
merge_reward_srv(_Args) ->
    SrvIds = sys_lib:srv_full_id(),
    send_info(?MODULE, info, [{merge_reward_srv, SrvIds}]),
    ok.

%% 功能关闭结算
close_reward() ->
    send_info(?MODULE, info, [{close_reward}]),
    ok.

%% 数据迁移到新主服的地方
move_to_new_main(Maps) ->
    NewMain = maps:get(new_main, Maps, undefined),
    case NewMain of
        #cluster_dynamic_srv{main_srv = NewMainSrvId, list = NewSrvList} ->  %% 此时新主服的分组信息可能尚未更新
            adventure_mine_mgr:info({move_to_new_main, NewMainSrvId, NewSrvList}),
            ok;
        _ ->
            false
    end.

%% 把某个ETS表的数据全数迁移
move_ets_to_new_main(EtsName, NewMainSrvId) ->
    ?INFO("名字~w 开始时间 ~w", [EtsName, date:unixtime(ms)]),
    L = ets:tab2list(EtsName),
    move_ets_to_new_main(L, EtsName, NewMainSrvId),
    ?INFO("名字~w 结束时间 ~w", [EtsName, date:unixtime(ms)]),
    ok.
move_ets_to_new_main([], _EtsName, _NewMainSrvId) ->
    ok;
move_ets_to_new_main(List, EtsName, NewMainSrvId) ->
    {MoveList, NextMoveList} = list_util:split(50, List),  %% 每次只取50个数据迁移，以免发送时数据量过大
    cluster_lib:cast(NewMainSrvId, d_ets_lib, save_d_ets, [EtsName, MoveList]),
    move_ets_to_new_main(NextMoveList, EtsName, NewMainSrvId).

%% 制造假数据用于测试
make_dirty() ->
    %% MineIds = adventure_mine_data:get_floor_mine(100),
    %% MineHoleList = init_mine(MineIds, [], []),
    %% List = lists:flatten([[#adventure_mine_floor{id = {Id, Id2 * 10}, list = MineHoleList} || Id2 <- lists:seq(1,10)] || Id <-  lists:seq(1, 1000)]),
    %% d_ets_lib:save_d_ets(adventure_mine_floor, List),
    ok.
