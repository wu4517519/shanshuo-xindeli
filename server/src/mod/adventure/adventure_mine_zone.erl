%%----------------------------------------------------
%% 每组的分功能
%%
%% @author 
%%----------------------------------------------------
-module(adventure_mine_zone).
-behaviour(gen_server).
-export([call_apply/2, apply/2]).
-export([info/2, cast/2, call/2, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {group_id = 0}).
-include("common.hrl").
-include("adventure_mine.hrl").
-include("partner.hrl").
-include("role.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc 同步操作处理
call_apply(Pid, {M, F, A}) ->
    call(Pid, {apply, M, F, A}).

%% @doc 异步操作处理
apply(Pid, {M, F, A}) ->
    info(Pid, {apply, M, F, A}).

%% @doc IFNO信息请求
info(undefined, _Info) -> skip;
info(Pid, Info) -> Pid ! Info.

%% @doc CAST信息请求
cast(Pid, Info) -> gen_server:cast(Pid, Info).

%% @doc CALL同步调用
call(undefined, _Info) ->
    {false, ?T("当前正在重新分组中")};
call(Pid, Info) ->
    ?CALL(Pid, Info).

start_link(GroupId) ->
    LocalName = list_to_atom(lists:concat(["adventure_mine_zone_", GroupId])),
    gen_server:start_link({local, LocalName}, ?MODULE, [GroupId], []).

init([GroupId]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{group_id = GroupId},
    ets:insert(adventure_mine_zone, {GroupId, self()}),
    %% util:set_timer(acc_hook_timer, ?minu_s, acc_hook),
    ?INFO("[~w]组[~w] 启动完成", [?MODULE, GroupId]),
    {ok, State}.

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

handle_info({stop, Reason}, State = #state{group_id = GroupId}) ->
    ?INFO("矿战接收到关闭信息:~w ~w", [Reason, GroupId]),
    {stop, Reason, State};

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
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
do_handle_call({can_combat, RoleId, Floor, RoomId}, _From, State = #state{group_id = GroupId}) ->
    Now = date:unixtime(),
    Lock = #adventure_mine_fight_lock{is_fight = IsFight} = adventure_mine_lib:get_lock(GroupId, Floor, RoomId),
    Reply =
        case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
            {ok, #adventure_mine_floor{list = List}} ->
                case lists:keyfind(RoomId, #adventure_mine_hole.room_id, List) of
                    _ when IsFight == ?true ->
                        {false, ?T("当前矿脉正在被挑战中")};
                    #adventure_mine_hole{role_id = RoleId} ->
                        {false, ?T("已经占领该矿脉")};
                    #adventure_mine_hole{cool_time = CoolTime} when CoolTime >= Now->
                        Min = max((CoolTime - Now) div 60, 1),
                        {false, util:fbin(?T("该矿脉现在还不能进攻哦，~w分钟后再来吧！"), [Min])};
                    MineHole = #adventure_mine_hole{} ->
                        NewLock = Lock#adventure_mine_fight_lock{is_fight = ?true, fight_rid = RoleId},
                        ets:insert(adventure_mine_fight_lock, NewLock),
                        {ok, MineHole};
                    _ ->
                        ?ERR("~w尝试挑战不存在的矿组~w层~w位置~w", [RoleId, GroupId, Floor, RoomId]),
                        {false, ?T("参数错误, 找不到该防守矿脉")}
                end;
            _ ->
                ?ERR("~w玩家尝试攻打不存在的矿组~w层~w位置~w", [RoleId, GroupId, Floor, RoomId]),
                {false, ?T("该矿脉不存在")}
        end,
    {reply, Reply, State};
do_handle_call({combat_win, RoleId, Floor, RoomId, ReplayId}, _From, State = #state{group_id = GroupId}) ->
    Now = date:unixtime(),
    Reply =
        case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
            {ok, MineFloor = #adventure_mine_floor{list = List}} ->
                case lists:keyfind(RoomId, #adventure_mine_hole.room_id, List) of
                    MineHole = #adventure_mine_hole{mine_id = MineId, role_id = TarRoleId  = {TarId, TarSrvId}, name = TarName} ->
                        AccHookGroup = #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
                        case lists:keyfind({Floor, RoomId}, #adventure_mine_hook.id, HookList) of
                            MineHook = #adventure_mine_hook{role_id = TarRoleId, plunder_count = PlunderCount, acc_hook_items = AccHookItems, log = Logs} when TarRoleId =/= {0, <<>>} ->
                                MaxFloor = adventure_mine_lib:get_max_floor(RoleId),
                                RewardRate = adventure_mine_data:get_plunder_reward(max(0, MaxFloor - Floor)),
                                LossRate = adventure_mine_data:get_plunder_loss(max(0, MaxFloor - Floor)),
                                {PlunderItems, NewAccItems} = case adventure_mine_data:get_const(rob_number) > PlunderCount of
                                                                  false ->  %% 超出次数无法掠夺
                                                                      {[], AccHookItems};
                                                                  _ ->
                                                                      Fun = fun({ItemIdT, NumT}, {Acc1, Acc2}) ->
                                                                          GetNumT = util:round(NumT * RewardRate / 1000),
                                                                          LossNumT = util:round(NumT * LossRate / 1000),
                                                                          {[{ItemIdT, GetNumT} | Acc1], [{ItemIdT, max(0, NumT - LossNumT)} | Acc2]}
                                                                      end,
                                                                      lists:foldl(Fun, {[], []}, AccHookItems)
                                                              end,
                                NewMineHook = MineHook#adventure_mine_hook{acc_hook_items = NewAccItems, plunder_count = PlunderCount + 1, log = [{RoleId, Now, PlunderItems} | Logs]},
                                NewAccHookGroup = AccHookGroup#adventure_mine_group_hook{list = lists:keyreplace({Floor, RoomId}, #adventure_mine_hook.id, HookList, NewMineHook)},
                                NewMineHole = MineHole#adventure_mine_hole{last_fight = RoleId, last_replay_id = ReplayId},
                                d_ets_lib:save_d_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, List, NewMineHole)}),
                                d_ets_lib:save_d_ets(adventure_mine_group_hook, NewAccHookGroup),
                                catch log:save(mine, {#{id => TarId, srv_id => TarSrvId, name => TarName}, util:fbin("~ts被掠夺~w玩家~w组~w层~w房~w资产~w剩余 ", [TarName, RoleId, GroupId, Floor, RoomId, PlunderItems, NewAccItems])}),
                                {ok, PlunderItems};
                            #adventure_mine_hook{role_id = OldRoleId} ->
                                ?ERR("~w掠夺矿战时组~w层~w位置~w的主人居然变更了~w", [RoleId, GroupId, Floor, RoomId, OldRoleId]),
                                {false, ?T("该矿暂时无法掠夺")};
                            _ ->  %% 没有数据，按机器人处理
                                PlunderItems = adventure_mine_data:get_hole_base_items(MineId),
                                NewMineHole = MineHole#adventure_mine_hole{last_fight = RoleId},
                                d_ets_lib:save_d_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, List, NewMineHole)}),
                                {ok, PlunderItems}
                        end;
                    _ ->
                        ?ERR("~w结算矿战1时有不存在的矿组~w层~w位置~w", [RoleId, GroupId, Floor, RoomId]),
                        {false, ?T("当前矿战已结算，请重新再来")}
                end;
            _ ->
                ?ERR("~w玩家结算矿战2时打不存在的矿组~w层~w位置~w", [RoleId, GroupId, Floor, RoomId]),
                {false, ?T("当前矿战已结算，请重新再来")}
        end,
    {reply, Reply, State};
do_handle_call({buy_miner, RoleId, Floor, RoomId, Type, MineId}, _From, State = #state{group_id = GroupId}) ->
    AccHookGroup = #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
    Reply =
        case lists:keyfind({Floor, RoomId}, #adventure_mine_hook.id, HookList) of
            MineHook = #adventure_mine_hook{role_id = RoleId, mine_id = MineId, primary_count = PrimaryCount, senior_count = SeniorCount} ->
                PrimaryMax = adventure_mine_data:get_const(primary_count),
                SeniorMax = adventure_mine_data:get_const(senior_count),
                if
                    Type == 1 andalso PrimaryCount < PrimaryMax ->
                        NewMineHook = MineHook#adventure_mine_hook{primary_count = PrimaryCount + 1},
                        NewAccHookGroup = AccHookGroup#adventure_mine_group_hook{list = lists:keyreplace({Floor, RoomId}, #adventure_mine_hook.id, HookList, NewMineHook)},
                        d_ets_lib:save_d_ets(adventure_mine_group_hook, NewAccHookGroup),
                        ok;
                    Type == 2 andalso SeniorCount < SeniorMax ->
                        NewMineHook = MineHook#adventure_mine_hook{senior_count = SeniorCount + 1},
                        NewAccHookGroup = AccHookGroup#adventure_mine_group_hook{list = lists:keyreplace({Floor, RoomId}, #adventure_mine_hook.id, HookList, NewMineHook)},
                        d_ets_lib:save_d_ets(adventure_mine_group_hook, NewAccHookGroup),
                        ok;
                    true ->
                        {false, ?T("该矿工购买次数已达上限")}
                end;
            MineHook = #adventure_mine_hook{} ->
                ?ERR("~w购买矿工组~w层~w位置~w的数据居然变更了~w", [RoleId, GroupId, Floor, RoomId, MineHook]),
                {false, ?T("该矿无法购买")};
            _ ->  %% 没有数据，怎么买的？
                ?ERR("~w购买矿工组~w层~w位置~w的数据居然不存在", [RoleId, GroupId, Floor, RoomId]),
                {false, ?T("该矿不存在")}
        end,
    {reply, Reply, State};
do_handle_call({give_up, RoleId, Floor, RoomId}, _From, State = #state{group_id = GroupId}) ->
    Reply =
        case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
            {ok, MineFloor = #adventure_mine_floor{list = List}} ->
                case lists:keyfind(RoomId, #adventure_mine_hole.room_id, List) of
                    MineHole = #adventure_mine_hole{mine_id = MineId, role_id = RoleId} -> %% 已经占领中的
                        {_, RobotIds, LevList, RobotName} = adventure_mine_data:get_mine_hole(MineId),
                        {RobotId, _} = util:rand_list(RobotIds, 2),
                        FaceId = util:rand_list(sky_ladder_data:get_const(robot_head)),
                        {Lev0, Lev1, Lev2} = util:rand_list(LevList),
                        AddLev = util:rand(Lev2, Lev1),
                        Lev = Lev0 + AddLev,
                        Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
                        Role = Role0#role{lev = Lev},
                        #{partners := Partners} = robot:get(Role, RobotId, #{}),
                        Power = lists:sum([PowerT ||#partner{power = PowerT} <- Partners]),
                        Defense = [#adventure_mine_pos{pos = PId, id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT } || #partner{id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT} <- Partners],
                        NewMineHole = MineHole#adventure_mine_hole{role_id = {0, <<>>}, lev = Lev, power = Power, face = FaceId, name = RobotName, defense = Defense, last_fight = {0, <<>>}, cool_time = 0, occupy_time = 0, last_replay_id = 0, robot_id = RobotId},
                        d_ets_lib:save_d_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, List, NewMineHole)}),
                        Owned = #adventure_mine_owned{list = MineList} = adventure_mine_lib:get_mine_owned(RoleId),
                        NewMineList = lists:keydelete({Floor, RoomId}, #adventure_mine_owned_data.id, MineList),
                        d_ets_lib:save_d_ets(adventure_mine_owned, Owned#adventure_mine_owned{list = NewMineList}),
                        %% 矿脉收益结算
                        GroupHook = #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
                        case lists:keyfind({Floor, RoomId}, #adventure_mine_hook.id, HookList) of
                            #adventure_mine_hook{role_id = RoleId, acc_hook_items = AccHookItems} ->
                                case AccHookItems =/= [] of
                                    true ->
                                        mail:send(RoleId, {?T("矿脉收益领取"), color:msg(?T("尊敬的冒险者，您在第~ts层的矿脉放弃了占领，现返还您在矿脉的剩余收益:"), [{green, Floor}]), items, AccHookItems, ?LS("矿战玩法")});
                                    _ ->
                                        skip
                                end;
                            T = #adventure_mine_hook{} ->
                                ?ERR("~w组~w层~w位置的矿脉有误，收益人员更替了~w", [GroupId, Floor, RoomId, T]);
                            _ ->
                                skip
                        end,
                        NewHookList = lists:keydelete({Floor, RoomId}, #adventure_mine_hook.id, HookList),
                        d_ets_lib:save_d_ets(adventure_mine_group_hook, GroupHook#adventure_mine_group_hook{list = NewHookList}),
                        ok;
                    _ ->
                        {false, ?T("该矿脉尚未占领")}
                end;
            _ ->
                ?ERR("~w玩家在矿战时布阵不存在的组~w层~w", [RoleId, GroupId, Floor]),
                {false, ?T("布阵的层不存在")}
        end,
    {reply, Reply, State};
do_handle_call({save_defense, RoleId, RoleName, RLev, RFace, Power, Floor, RoomId, FormationType, Defense, HallowsId, CanOwnedNum}, _From, State = #state{group_id = GroupId}) ->
    Reply =
        case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
            {ok, MineFloor = #adventure_mine_floor{list = List}} ->
                case lists:keyfind(RoomId, #adventure_mine_hole.room_id, List) of
                    MineHole = #adventure_mine_hole{role_id = RoleId} -> %% 已经占领中的，更改阵容
                        NewMineHole = MineHole#adventure_mine_hole{power = Power, defense = Defense, formation_type = FormationType, hallows_id = HallowsId},
                        d_ets_lib:save_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, List, NewMineHole)}),
                        PIds = [PId || #adventure_mine_pos{id = PId} <- Defense],
                        Owned = #adventure_mine_owned{list = MineList} = adventure_mine_lib:get_mine_owned(RoleId),
                        NewMineList = lists:keystore({Floor, RoomId}, #adventure_mine_owned_data.id, MineList, #adventure_mine_owned_data{id = {Floor, RoomId}, pos = PIds}),
                        d_ets_lib:save_ets(adventure_mine_owned, Owned#adventure_mine_owned{list = NewMineList}),
                        role_trigger:async_fire(RoleId, #evt_mine_save_defense{}),
                        ok;
                    MineHole = #adventure_mine_hole{role_id = OldRoleId = {_, BSrvId}, mine_id = MineId, last_fight = RoleId, last_replay_id = LastReplayId}->  %% 已攻占成功，准备占领
                        ets:delete(adventure_mine_fight_lock, {GroupId, Floor, RoomId}),
                        OwnedNum = adventure_mine_lib:get_mine_owned_num(RoleId),
                        case CanOwnedNum > OwnedNum of
                            true ->
                                Now = date:unixtime(),
                                NewMineHole = MineHole#adventure_mine_hole{role_id = RoleId, name = RoleName, lev = RLev, face = RFace, power = Power, defense = Defense, formation_type = FormationType, hallows_id = HallowsId, occupy_time = Now, last_fight = {0, <<>>}, cool_time = Now + ?minu_s(adventure_mine_data:get_const(protect_time))},
                                d_ets_lib:save_d_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, List, NewMineHole)}),
                                PIds = [PId || #adventure_mine_pos{id = PId} <- Defense],
                                case BSrvId == <<>> of
                                    false ->
                                        cluster_lib:cast(BSrvId, adventure_mine_mgr, info, [{change_log, OldRoleId, LastReplayId}]);
                                    _ ->
                                        skip
                                end,
                                change_owned(GroupId, Floor, RoomId, MineId, OldRoleId, RoleId, RoleName, PIds),
                                role_trigger:async_fire(RoleId, #evt_mine_owned{}),
                                role:pack_send(OldRoleId, 20642, {adventure_mine_lib:get_lock_partner_ids(OldRoleId)}),
                                ok;
                            _ ->
                                {false, ?T("已达到可占领上限")}
                        end;
                    _ ->
                        {false, ?T("请先攻占该矿脉才可以占领")}
                end;
            _ ->
                ?ERR("~w玩家在矿战时布阵不存在的组~w层~w", [RoleId, GroupId, Floor]),
                {false, ?T("布阵的层不存在")}
        end,
    {reply, Reply, State};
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
do_handle_info(acc_hook, State = #state{group_id = GroupId}) ->
    AccHookGroup = #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
    Now = date:unixtime(),
    NewHookList = do_acc_hook(HookList, [], Now, GroupId),
    NewAccHookGroup = AccHookGroup#adventure_mine_group_hook{list = NewHookList},
    d_ets_lib:save_d_ets(adventure_mine_group_hook, NewAccHookGroup),
    util:set_timer(acc_hook_timer, ?minu_s, acc_hook),
    {noreply, State};
%% 手动剔除战斗锁，战斗对象对得上才解锁
do_handle_info({unlock_mine_manual, Floor, RoomId, RoleId}, State = #state{group_id = GroupId}) ->
    case ets:lookup(adventure_mine_fight_lock, {GroupId, Floor, RoomId}) of
        [#adventure_mine_fight_lock{fight_rid = RoleId}] ->
            ets:delete(adventure_mine_fight_lock, {GroupId, Floor, RoomId});
        _ ->
%%            ?ERR("~w尝试手动去除矿战战斗锁 ~w ~w ~w", [RoleId, GroupId, Floor, RoomId]),
            skip
    end,
    {noreply, State};
%% 延时剔除战斗锁
do_handle_info({unlock_mine_delayed, Floor, RoomId}, State) ->
    erlang:send_after(?sec_ms(adventure_mine_data:get_const(count_down)), self(), {unlock_mine, Floor, RoomId}),
    {noreply, State};
%% 剔除战斗锁
do_handle_info({unlock_mine, Floor, RoomId}, State = #state{group_id = GroupId}) ->
    ets:delete(adventure_mine_fight_lock, {GroupId, Floor, RoomId}),
    {noreply, State};
do_handle_info({gm_clear_time, Floor}, State = #state{group_id = GroupId}) ->
    case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
        {ok, MineFloor = #adventure_mine_floor{list = List}} ->
            NewList = [Hole#adventure_mine_hole{cool_time = 0, occupy_time = 0} || Hole = #adventure_mine_hole{} <- List],
            d_ets_lib:save_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = NewList}),
            ok;
        _ ->
            skip
    end,
    {noreply, State};
do_handle_info({close_reward}, State = #state{group_id = GroupId}) ->  %% 功能关闭结算
    #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
    close_reward(HookList, [], GroupId),
    {noreply, State};
%% do_handle_info({advance_reward_srv, SrvIds}, State = #state{group_id = GroupId}) ->  %% 通知合服结算
%%     AccHookGroup = #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
%%     NewHookList = advance_reward(HookList, [], SrvIds, GroupId),
%%     NewAccHookGroup = AccHookGroup#adventure_mine_group_hook{list = NewHookList},
%%     d_ets_lib:save_d_ets(adventure_mine_group_hook, NewAccHookGroup),
%%     {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

%% 计算累计
do_acc_hook([], List, _Now, _GroupId) ->
    List;
do_acc_hook([MineHook = #adventure_mine_hook{id = {Floor, RoomId}, mine_id = MineId, role_id = RoleId, last_hook_time = LastHookTime, acc_hook_items = AccHookItems, acc_hook_time = AccHookTime, primary_count = PrimaryCount, senior_count = SeniorCount} | Other], List, Now, GroupId) ->
    MaxFloor = adventure_mine_lib:get_max_floor(RoleId),
    DecRate = adventure_mine_data:get_dec_rate(MaxFloor - Floor),
    MaxLimit = adventure_mine_data:get_max_time(MineId) + PrimaryCount * adventure_mine_data:get_const(primary_time) + SeniorCount * adventure_mine_data:get_const(senior_time), %% 分钟
    MaxHookTime = ?minu_s(MaxLimit),
    NTime = min(min(Now - LastHookTime, ?minu_s(MaxLimit)), ?minu_s(MaxLimit) - AccHookTime),
    BaseNum = max(1, util:floor(NTime / ?minu_s)),
    AddItems = [{ItemIdT, util:round(NumT * BaseNum * (1000 - DecRate) / 1000)}|| {ItemIdT, NumT} <- adventure_mine_data:get_hole_hook_items(MineId)],
    NewAccItems = item_lib:merge(AddItems, AccHookItems),
    NewAccHookTime = AccHookTime + ?minu_s(BaseNum),
    case NewAccHookTime >= MaxHookTime of
        true ->
            case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
                {ok, MineFloor = #adventure_mine_floor{list = HoleList}} ->
                    case lists:keyfind(RoomId, #adventure_mine_hole.room_id, HoleList) of
                        MineHole = #adventure_mine_hole{mine_id = MineId, role_id = RoleId} -> %% 已经占领中的
                            {_, RobotIds, LevList, RobotName} = adventure_mine_data:get_mine_hole(MineId),
                            {RobotId, _} = util:rand_list(RobotIds, 2),
                            FaceId = util:rand_list(sky_ladder_data:get_const(robot_head)),
                            {Lev0, Lev1, Lev2} = util:rand_list(LevList),
                            AddLev = util:rand(Lev2, Lev1),
                            Lev = Lev0 + AddLev,
                            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
                            Role = Role0#role{lev = Lev},
                            #{partners := Partners} = robot:get(Role, RobotId, #{}),
                            Power = lists:sum([PowerT ||#partner{power = PowerT} <- Partners]),
                            Defense = [#adventure_mine_pos{pos = PId, id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT } || #partner{id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT} <- Partners],
                            NewMineHole = MineHole#adventure_mine_hole{role_id = {0, <<>>}, lev = Lev, power = Power, face = FaceId, name = RobotName, defense = Defense, robot_id = RobotId},
                            d_ets_lib:save_d_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, HoleList, NewMineHole)}),
                            Owned = #adventure_mine_owned{list = MineList} = adventure_mine_lib:get_mine_owned(RoleId),
                            NewMineList = lists:keydelete({Floor, RoomId}, #adventure_mine_owned_data.id, MineList),
                            role:pack_send(RoleId, 20642, {lists:flatten([Pos || #adventure_mine_owned_data{pos = Pos} <- NewMineList])}),
                            d_ets_lib:save_ets(adventure_mine_owned, Owned#adventure_mine_owned{list = NewMineList});
                        _ERR ->
                            ?ERR("~w玩家在矿战计算收益时时不存在的组~w层~w房~w是~w", [RoleId, GroupId, Floor, RoomId, _ERR]),
                            skip
                    end;
                _ ->
                    ?ERR("~w玩家在矿战计算收益时时不存在的组~w层~w", [RoleId, GroupId, Floor]),
                    skip
            end,
            mail:send(RoleId, {?T("矿脉收益领取"), color:msg(?T("尊敬的冒险者，您在第~ts层的矿脉已达到最大收益，现返还您在矿脉的收益:"), [{green, Floor}]), items, NewAccItems, ?LS("矿战玩法")}),
            do_acc_hook(Other, List, Now, GroupId);
        _ ->
            NewMineHook = MineHook#adventure_mine_hook{last_hook_time = Now, acc_hook_items = NewAccItems, acc_hook_time = NewAccHookTime},
            do_acc_hook(Other, [NewMineHook | List], Now, GroupId)
    end.

%% 更改矿脉的主人
change_owned(GroupId, Floor, RoomId, MIneId, OldRoleId, RoleId = {Rid, SrvId}, RoleName, PIds) ->
    %% 自己的矿脉数据
    Owned = #adventure_mine_owned{list = MineList} = adventure_mine_lib:get_mine_owned(RoleId),
    NewMineList = lists:keystore({Floor, RoomId}, #adventure_mine_owned_data.id, MineList, #adventure_mine_owned_data{id = {Floor, RoomId}, pos = PIds}),
    d_ets_lib:save_ets(adventure_mine_owned, Owned#adventure_mine_owned{list = NewMineList}),
    %% 别人的矿脉数据
    case OldRoleId =/= {0, <<>>} of
        true ->
            TarOwned = #adventure_mine_owned{list = TarMineList} = adventure_mine_lib:get_mine_owned(OldRoleId),
            NewTarMineList = lists:keydelete({Floor, RoomId}, #adventure_mine_owned_data.id, TarMineList),
            d_ets_lib:save_ets(adventure_mine_owned, TarOwned#adventure_mine_owned{list = NewTarMineList});
        _ ->
            skip
    end,
    %% 矿脉收益更换
    GroupHook = #adventure_mine_group_hook{list = HookList} = adventure_mine_lib:get_mine_hook_group(GroupId),
    case lists:keyfind({Floor, RoomId}, #adventure_mine_hook.id, HookList) of
        #adventure_mine_hook{role_id = OldRoleId, acc_hook_items = AccHookItems} ->
            case AccHookItems =/= [] of
                true ->
                    mail:send(OldRoleId, {?T("矿脉被抢占"), color:msg(?T("尊敬的冒险者，您在第~ts层的矿脉被占领了，现返还您在矿脉的剩余收益:"), [{green, Floor}]), items, AccHookItems, ?LS("矿战玩法")});
                _ ->
                    skip
            end;
        T = #adventure_mine_hook{} ->
            ?ERR("~w组~w层~w位置的矿脉有误，收益人员更替了~w", [GroupId, Floor, RoomId, T]);
        _ ->
            skip
    end,
    Now = date:unixtime(),
    NewMineHook = #adventure_mine_hook{id = {Floor, RoomId}, role_id = RoleId, mine_id = MIneId, last_hook_time = Now, occupy_time = Now},
    NewHookList = lists:keystore({Floor, RoomId}, #adventure_mine_hook.id, HookList, NewMineHook),
    d_ets_lib:save_d_ets(adventure_mine_group_hook, GroupHook#adventure_mine_group_hook{list = NewHookList}),
    catch log:save(mine, {#{id => Rid, srv_id => SrvId, name => RoleName}, util:fbin("~ts占领~w玩家~w组~w层~w房 ", [RoleName, OldRoleId, GroupId, Floor, RoomId])}),
    ok.

%% 计算累计
advance_reward([], List, _SrvIds, _GroupId) ->
    List;
advance_reward([MineHook = #adventure_mine_hook{id = {Floor, RoomId}, role_id = RoleId =  {_, SrvId}, mine_id = MineId, acc_hook_items = AccHookItems} | Other], List, SrvIds, GroupId) ->
    case lists:member(SrvId, SrvIds) of
        true ->  %% 服务器ID在合服范围内
            case adventure_mine_lib:get_adventure_mine_floor(GroupId, Floor) of
                {ok, MineFloor = #adventure_mine_floor{list = HoleList}} ->
                    case lists:keyfind(RoomId, #adventure_mine_hole.room_id, HoleList) of
                        MineHole = #adventure_mine_hole{mine_id = MineId, role_id = RoleId} -> %% 已经占领中的
                            {_, RobotIds, LevList, RobotName} = adventure_mine_data:get_mine_hole(MineId),
                            {RobotId, _} = util:rand_list(RobotIds, 2),
                            FaceId = util:rand_list(sky_ladder_data:get_const(robot_head)),
                            {Lev0, Lev1, Lev2} = util:rand_list(LevList),
                            AddLev = util:rand(Lev2, Lev1),
                            Lev = Lev0 + AddLev,
                            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
                            Role = Role0#role{lev = Lev},
                            #{partners := Partners} = robot:get(Role, RobotId, #{}),
                            Power = lists:sum([PowerT ||#partner{power = PowerT} <- Partners]),
                            Defense = [#adventure_mine_pos{pos = PId, id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT } || #partner{id = PId, bid = PBId, lev = PLev, star = PStar, break_lev = BreakLev, power = PowerT} <- Partners],
                            NewMineHole = MineHole#adventure_mine_hole{role_id = {0, <<>>}, lev = Lev, power = Power, face = FaceId, name = RobotName, defense = Defense, last_fight = {0, <<>>}, cool_time = 0, occupy_time = 0, last_replay_id = 0, robot_id = RobotId},
                            d_ets_lib:save_d_ets(adventure_mine_floor, MineFloor#adventure_mine_floor{list = lists:keyreplace(RoomId, #adventure_mine_hole.room_id, HoleList, NewMineHole)}),
                            Owned = #adventure_mine_owned{list = MineList} = adventure_mine_lib:get_mine_owned(RoleId),
                            NewMineList = lists:keydelete({Floor, RoomId}, #adventure_mine_owned_data.id, MineList),
                            d_ets_lib:save_ets(adventure_mine_owned, Owned#adventure_mine_owned{list = NewMineList});
                        _ERR ->
                            ?ERR("~w玩家在矿战合服结算时不存在的组~w层~w房~w是~w", [RoleId, GroupId, Floor, RoomId, _ERR]),
                            skip
                    end;
                _ ->
                    ?ERR("~w玩家在矿战合服结算时时不存在的组~w层~w", [RoleId, GroupId, Floor]),
                    skip
            end,
            mail:send(RoleId, {?T("矿脉收益合服结算"), color:msg(?T("尊敬的冒险者，由于进行合服操作，您在第~ts层的矿脉进行了提前结算，现返还您在矿脉的收益:"), [{green, Floor}]), items, AccHookItems, ?LS("矿战玩法")}),
            advance_reward(Other, List, SrvIds, GroupId);
        _ ->
            advance_reward(Other, [MineHook | List], SrvIds, GroupId)
    end.

%% 计算累计
close_reward([], List, _GroupId) ->
    List;
close_reward([#adventure_mine_hook{id = {Floor, RoomId}, role_id = RoleId, mine_id = MineId, acc_hook_items = AccHookItems} | Other], List, GroupId) ->
    mail:send(RoleId, {?T("矿脉占领结算"), color:msg(?T("亲爱的冒险家您好，冒险矿战由于体验不佳，暂时关闭，系统自动返还您在本轮矿战中未结算的占矿奖励。以下是返还的奖励："), []), items, AccHookItems, ?LS("矿战玩法")}),
    ?INFO("功能关闭结算: role_id = ~w, mine_id=~w acc_hook_items=~w room=~w", [RoleId, MineId, AccHookItems, {Floor, RoomId, GroupId}]),
    close_reward(Other, List, GroupId).
