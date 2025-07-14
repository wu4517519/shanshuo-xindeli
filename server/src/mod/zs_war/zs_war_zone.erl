%%----------------------------------------------------
%% 众战场战区处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(zs_war_zone).
-behaviour(gen_fsm).
-export(
   [
    info/2
    ,cast/2
    ,call/2
    ,start/1
    ,camp_name/1
   ]
  ).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([match/2, stat/2]).
-record(state, {
          ts = 0
          ,timeout = 0
         }).
-include("common.hrl").
-include("role.hrl").
-include("zs_war.hrl").
-include("say.hrl").
-include("unit.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("game_assets.hrl").

%% @doc INFO信息请求
info(RoleId = {_, _}, Info) ->
    case ets:lookup(zs_war_role, RoleId) of 
        [{_, ZonePid}] when is_pid(ZonePid) -> info(ZonePid, Info);
        _ ->
            case zs_war_mgr:get_server() of 
                {_, MainNode} when MainNode =/= node() -> %% 跨服活动
                    case cluster_lib:call({node, MainNode}, ets, lookup, [zs_war_role, RoleId]) of 
                        [{_, ZonePid}] when is_pid(ZonePid) -> info(ZonePid, Info);
                        _ -> not_pid 
                    end;
                _ -> not_pid_local
            end 
    end;
info(Pid, Info) ->
    Pid ! Info.

%% @doc cast异步请求
cast(Pid, Event) ->
    gen_fsm:send_all_state_event(Pid, Event).

%% @doc call同步请求
call(Pid, Event) ->
    ?GFCALL(Pid, Event).

start(Info = #{group := Group, zone := Zone})->
    LocalName = list_to_atom(lists:concat(["zs_war_", Group, "_", Zone])),
    gen_fsm:start({local, LocalName}, ?MODULE, [Info], []).

init([#{group := Group, zone := Zone, a_list := AList, b_list := BList, type := Type}])->
    ?INFO("开始启动:group:~w zone:~w a_num:~w b_num:~w", [Group, Zone, length(AList), length(BList)]),
    process_flag(trap_exit, true),
    put(is_kf, Type =:= ?zs_war_type_group),
    put(idx, 1),
    put(group, Group),
    put(zone, Zone),
    put({pos_y_list, ?zs_war_camp_a}, ?zs_war_pos_y_list),
    put({pos_y_list, ?zs_war_camp_b}, ?zs_war_pos_y_list),
    put({pos_x_list, ?zs_war_camp_a}, ?zs_war_a_pos_x_list),
    put({pos_x_list, ?zs_war_camp_b}, ?zs_war_b_pos_x_list),
    put({power, ?zs_war_camp_a}, 0),
    put({power, ?zs_war_camp_b}, 0),
    NewAList = [init_pos(R#zs_war_role{camp = ?zs_war_camp_a}) || R <- AList],
    NewBList = [init_pos(R#zs_war_role{camp = ?zs_war_camp_b}) || R <- BList],
    put(role_list, NewAList ++ NewBList),
    put({role_num, ?zs_war_camp_a}, length(NewAList)),
    put({role_num, ?zs_war_camp_b}, length(NewBList)),
    put({score, ?zs_war_camp_a}, 0),
    put({score, ?zs_war_camp_b}, 0),
    put(guard_list, init_guard()),
    IdelTimeout = zs_war_data:get_const(match_time) * 1000,
    State = #state{ts = date:now(), timeout = IdelTimeout},
    self() ! init,
    erlang:send_after(?zs_war_first_timeout * 1000, self(), move),
    ?INFO("启动完成:zs_war_~w_~w", [Group, Zone]),
    {ok, match, State, IdelTimeout}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%% 初始化处理
handle_info(init, StateName, State) ->
    [role:apply(async, RolePid, {zs_war, sync_ui_status, []}) ||
     #zs_war_role{pid = RolePid} <- get(role_list), is_pid(RolePid)],
    init_robot(),
    send(all, all, 21403, {3}),
    continue(StateName, State);

%% @doc 给玩家推送战场信息
handle_info({push_info, RoleId, RolePid}, StateName, State) ->
    role:pack_send(proxy, RolePid, 21410, {0, get(role_list)}),
    role:pack_send(proxy, RolePid, 21412, pack_21412()),
    role:pack_send(proxy, RolePid, 21413, {0, get(guard_list)}),
    case get_role(RoleId) of
        R = #zs_war_role{skill_list = SkillList, start_time = StartTime, num = CNum, win_acc = Win} ->
            Time = StartTime - date:unixtime(),
            case Time > 0 of
                true -> send(R, ?true, 21409, {Time});
                _ -> skip
            end,
            send(R, all, 21425, {get(group), CNum, Win}),
            %% send(R, all, 21426, {CNumList, WinList}),
            send(R, all, 21420, {SkillList});
        _ -> skip
    end,
    continue(StateName, State);

%% %% @doc 推送挑战次数信息
%% handle_info({push_combat_info, RoleId, _RolePid}, StateName, State) ->
%%     case get_role(RoleId) of
%%         R = #zs_war_role{num = CNum, win_acc = Win, cnum_list = CNumList, win_list = WinList} ->
%%             send(R, all, 21425, {get(group), CNum, Win}),
%%             send(R, all, 21426, {CNumList, WinList});
%%         _ -> skip 
%%     end,
%%     continue(StateName, State);

%% 同步UI状态
handle_info({sync_ui_status, RoleId, RolePid, UI}, StateName = match, State) ->
    case get_role(RoleId) of
        R = #zs_war_role{} ->
            update_role(R#zs_war_role{pid = RolePid, in_ui = UI});
        _  -> pass 
    end,
    continue(StateName, State);

%% 同步阵法信息
handle_info({sync_formation, RoleId, FormationType, PosInfo}, StateName = match, State) ->
    case get_role(RoleId) of
        R = #zs_war_role{status = Status, partner_hp = []} when Status =/= ?zs_war_role_status_combat ->
            update_role(R#zs_war_role{formation_type = FormationType, pos_info = PosInfo});
        R = #zs_war_role{} ->
            update_role(R#zs_war_role{formation_type = FormationType});
        _  -> pass 
    end,
    continue(StateName, State);

%% 进入战场
handle_info({enter, ZsRole = #zs_war_role{id = RoleId, pid = RolePid, pos_info = PosInfo}}, StateName = match, State) ->
    case get_role(RoleId) of
        false ->
            ANum = get({role_num, ?zs_war_camp_a}),
            BNum = get({role_num, ?zs_war_camp_b}),
            APower = get({power, ?zs_war_camp_a}),
            BPower = get({power, ?zs_war_camp_b}),
            Camp = if
                ANum < BNum -> ?zs_war_camp_a;
                ANum > BNum -> ?zs_war_camp_b;
                APower < BPower -> ?zs_war_camp_a;
                APower > BPower -> ?zs_war_camp_b;
                true -> util:rand_list([?zs_war_camp_a, ?zs_war_camp_b])
            end,
            put({role_num, Camp}, get({role_num, Camp}) + 1),
            NewZsRole = init_pos(ZsRole#zs_war_role{camp = Camp, in_ui = ?true}),
            send(NewZsRole, all, 21403, {3}),
            send(all, ?true, 21410, {1, [NewZsRole]}),
            #{min_lev := MinLev, max_lev := MaxLev, name := GroupName} = zs_war_data:group_data(get(group)),
            role:pack_send(proxy, RolePid, 21401, {?true, util:fbin(?T("成功报名~w-~w等级段~ts战场"), [MinLev, MaxLev, GroupName])}),
            put(role_list, [NewZsRole | get(role_list)]);
        OldZsRole = #zs_war_role{partner_hp = []} ->
            role:pack_send(proxy, RolePid, 21401, {?true, ?T("报名成功")}),
            update_role(OldZsRole#zs_war_role{pid = RolePid, pos_info = PosInfo, in_ui = ?true});
        OldZsRole ->
            role:pack_send(proxy, RolePid, 21401, {?true, ?T("报名成功")}),
            update_role(OldZsRole#zs_war_role{pid = RolePid, in_ui = ?true})
    end,
    continue(StateName, State);

%% 移动处理
handle_info(move, StateName = match, State) ->
    Now = date:unixtime(),
    move_match(Now),
    guard_diff_hp_effect(Now),
    erlang:send_after(?zs_war_move_tick, self(), move),
    continue(StateName, State);

%% 战斗状态处理
handle_info({combat_cancel, RoleId}, StateName = match, State) ->
    case get_role(RoleId) of
        ZsRole = #zs_war_role{status = ?zs_war_role_status_combat} ->
            update_and_push_role(ZsRole#zs_war_role{status = ?zs_war_role_status_normal, combat_cd_time = date:unixtime() + ?zs_war_combat_win_timeout});
        _ -> skip
    end,
    continue(StateName, State);
handle_info({clear_combat, RoleId, TarRoleId}, StateName = match, State) ->
    case get_role(RoleId) of
        R = #zs_war_role{combat_role_id = TarRoleId} -> update_role(R#zs_war_role{combat_role_id = {0, <<>>}});
        _ -> skip
    end,
    continue(StateName, State);

%% 战斗结算处理
handle_info({combat_over, RoleId, TarRoleId, CombatResult}, StateName = match, State) ->
    try
        combat_over(get_role(RoleId), get_role(TarRoleId), CombatResult, date:unixtime()),
        send(all, ?true, 21412, pack_21412())
    catch
        _C:_E -> ?ERR("角色~w pk ~w  err: ~w ~w ~w", [RoleId, TarRoleId, _C, _E, erlang:get_stacktrace()])
    end,
    continue(StateName, State);

%% 机器人AI处理
handle_info({robot_ai, RobotId, N}, StateName = match, State) ->
    robot_ai(get_role(RobotId), N),
    continue(StateName, State);

%% 使用技能处理
handle_info({use_skill, RoleId, SkillId, Ext}, StateName = match, State) ->
    try
        use_skill(get_role(RoleId), zs_war_data:get_skill(SkillId), Ext)
    catch
        _C:_E -> ?ERR("角色~w 使用技能:~w err: ~w ~w ~w", [RoleId, SkillId, _C, _E, erlang:get_stacktrace()])
    end,
    continue(StateName, State);

%% 删除技能效果
handle_info({del_skill_effect, RoleId, SkillEff}, StateName, State) ->
    case get_role(RoleId) of
        R = #zs_war_role{skill_effect = SkillEffect, status = ?zs_war_role_status_stop} when SkillEff =:= ?zs_war_skill_eff_stop ->
            update_and_push_role(R#zs_war_role{skill_effect = lists:delete(SkillEff, SkillEffect), status = ?zs_war_role_status_normal});
        R = #zs_war_role{skill_effect = SkillEffect} when SkillEff =:= ?zs_war_skill_eff_upspeed ->
            update_and_push_role(R#zs_war_role{skill_effect = lists:delete(SkillEff, SkillEffect)});
        R = #zs_war_role{skill_effect = SkillEffect} ->
            update_and_push_role(R#zs_war_role{skill_effect = lists:delete(SkillEff, SkillEffect)});
        _ -> skip
    end,
    continue(StateName, State);

%% %% 挑战次数奖励领取
%% handle_info({reward, RoleId, RolePid, Type, Num}, StateName, State) ->
%%     case zs_war_data:acc_items({get(group), Type, Num}) of 
%%         Data = #{} ->
%%             case get_role(RoleId) of
%%                 R = #zs_war_role{win_list = List} when Type =:= 1 ->
%%                     case lists:member(Num, List) of 
%%                         true ->
%%                             role:pack_send(proxy, RolePid, 21427, {?false, ?T("奖励已领取"), Type, Num});
%%                         _ ->
%%                             update_role(R#zs_war_role{win_list = [Num | List]}),
%%                             role:apply(async, RolePid, {zs_war, apply_reward, [Data]}) 
%%                     end;
%%                 R = #zs_war_role{cnum_list = List} ->
%%                     case lists:member(Num, List) of 
%%                         true ->
%%                             role:pack_send(proxy, RolePid, 21427, {?false, ?T("奖励已领取"), Type, Num});
%%                         _ ->
%%                             update_role(R#zs_war_role{cnum_list = [Num | List]}),
%%                             role:apply(async, RolePid, {zs_war, apply_reward, [Data]}) 
%%                     end;
%%                 _ ->
%%                     role:pack_send(proxy, RolePid, 21427, {?false, ?T("查找不到角色信息"), Type, Num})
%%             end;
%%         _ -> 
%%             role:pack_send(proxy, RolePid, 21427, {?false, ?T("奖励配置不存在"), Type, Num})
%%     end,
%%     continue(StateName, State);

handle_info({stop, Flag}, StateName, State) ->
    ?INFO("接收到结束命令:~w", [Flag]),
    continue(StateName, State#state{ts = date:now(), timeout=1});

handle_info(_Info, StateName, State) ->
    ?INFO("~w=>接收到非法信息:~w", [StateName, _Info]),
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    [role:apply(async, RolePid, {fun(R) -> combat:stop(list_util:keyfind(?COMBAT_TYPE_ZS_WAR,R#role.combat_type_list,0),stop),ok end})
     || #zs_war_role{pid = RolePid} <- get(role_list), is_pid(RolePid)],
    ?INFO("关闭:group:~w zone:~w", [get(group), get(zone)]),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    {next_state, StateName, State, date:time_left(Timeout, Ts)}.

continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    {reply, Reply, StateName, State, date:time_left(Timeout, Ts)}.

%% 空闲
match(timeout, State) ->
    reward(),
    continue(stat, State#state{ts = date:now(), timeout = 1500});
match(_Any, State) ->
    continue(match, State).

%% 统计延时处理
stat(timeout, State) ->
    {stop, normal, State};
stat(_Any, State) ->
    continue(stat, State).

%% 获取角色
get_role(RoleId) ->
    lists:keyfind(RoleId, #zs_war_role.id, get(role_list)).

%% 更新角色
update_role(RL) when is_list(RL) ->
    [update_role(R) || R <- RL];
update_role(ZsRole = #zs_war_role{id = RoleId}) ->
    put(role_list, lists:keyreplace(RoleId, #zs_war_role.id, get(role_list), ZsRole)).

%% 推送并更新
update_and_push_role(R) ->
    update_and_push_role(R, 3).
update_and_push_role([], _Type) -> ok;
update_and_push_role(ZsRole = #zs_war_role{}, Type) ->
    send(all, ?true, 21410, {Type, [ZsRole]}),
    update_role(ZsRole);
update_and_push_role(RL, Type) ->
    send(all, ?true, 21410, {Type, RL}),
    update_role(RL).

%% @doc 初始化位置
init_pos(ZsRole = #zs_war_role{camp = Camp, max_power = MaxPower}) ->
    [PosY | Ty] = get({pos_y_list, Camp}),
    [PosX | Tx] = get({pos_x_list, Camp}),
    case Ty of
        [] ->
            put({pos_y_list, Camp}, ?zs_war_pos_y_list),
            put({pos_x_list, Camp}, Tx ++ [PosX]);
        _ ->
            put({pos_y_list, Camp}, Ty)
    end,
    put({power, Camp}, get({power, Camp}) + MaxPower),
    SkillList = [{SId, 0, 0} || SId <- zs_war_data:list_skill(Camp)],
    Now = date:unixtime(),
    ZsRole#zs_war_role{pos_x = PosX, pos_y = PosY, start_time = Now + ?zs_war_first_timeout, move_cd_time = Now + ?zs_war_first_timeout, skill_list = SkillList, combat_cd_time = Now + ?zs_war_first_timeout, zone_id = get(zone), zone_pid = self()}.

%% 初始化机器人
init_robot() ->
    ANum = get({role_num, ?zs_war_camp_a}),
    BNum = get({role_num, ?zs_war_camp_b}),
    Num = ANum + BNum,
    case Num < zs_war_data:get_const(robot_limit) of
        true ->
            [R = #zs_war_role{power = Power} | _] = util:keys_sort([{asc, #zs_war_role.power}], get(role_list)),
            case zs_war_data:get_robot({get(group), Power}) of 
                Data = #{a_robot_list := ARobotList, b_robot_list := BRobotList} ->
                    do_init_robot(ANum, zs_war_data:get_const(robot_limit) div 2, ?zs_war_camp_a, R, ARobotList, Data),
                    do_init_robot(BNum, zs_war_data:get_const(robot_limit) div 2, ?zs_war_camp_b, R, BRobotList, Data);
                _ -> pass 
            end;
        _ -> skip
    end.
do_init_robot(Num, Max, Camp, R = #zs_war_role{lev = Lev, power = Power}, RobotList = [_ | _], Data = #{attr_correction := [{MinPowerRatio, MaxPowerRatio}], lev_correction := [{MinLev, MaxLev}]}) when Num < Max ->
    #{min_lev := GroupMinLev, max_lev := GroupMaxLev} = zs_war_data:group_data(get(group)),
    put({role_num, Camp}, get({role_num, Camp}) + 1),
    Lev1 = util:check_range(Lev + util:rand(MinLev, MaxLev), GroupMinLev, GroupMaxLev),
    Power1 = round(Power * util:rand(MinPowerRatio, MaxPowerRatio) / 1000),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    RoleId = {get_id(), <<>>},
    RobotId = util:rand_list(RobotList),
    #{formation := Formation} = robot_data:get(RobotId),
    {FormationType, _FormationLev, _} = util:rand_list(Formation, 3),
    NewR = init_pos(#zs_war_role{id = RoleId, name = Name, face = 10001, lookid = 10001, lev = Lev1, robot_id = RobotId, is_robot = ?true, camp = Camp, group = get(group), power = Power1, max_power = Power1, formation_type = FormationType}),
    put(role_list, [NewR | get(role_list)]),
    erlang:send_after(util:rand(10000, 20000), self(), {robot_ai, RoleId, 0}),
    do_init_robot(Num + 1, Max, Camp, R, RobotList, Data);
do_init_robot(_Num, _Max, _Camp, _R, _RobotList, _Data) ->
    ok.

%% @doc 机器人AI处理
robot_ai(R = #zs_war_role{id = RoleId, camp = Camp}, N) ->
    SId = util:rand_list(zs_war_data:list_skill(Camp)),
    case catch use_skill(R, zs_war_data:get_skill(SId), #{}) of
        true ->
            erlang:send_after(util:rand(30000, 60000), self(), {robot_ai, RoleId, N + 1});
        _ ->
            erlang:send_after(util:rand(5000, 15000), self(), {robot_ai, RoleId, N + 1})
    end;
robot_ai(_, _N) ->
    ok.

%% 获取当前战场唯一ID
get_id() ->
    put(idx, get(idx) + 1).

%% 初始化守卫
init_guard() ->
    [do_init_guard(I) || I <- zs_war_data:list_guard(get(group))].
do_init_guard(Id) ->
    #zs_war_guard_data{camp = Camp, bid = Bid, pos_x = PosX, pos_y = PosY, max_hp = MaxHp} = zs_war_data:get_guard({get(group), Id}),
    #zs_war_guard{id = Id, camp = Camp, bid = Bid, pos_x = PosX, pos_y = PosY, max_hp = MaxHp, hp = MaxHp}.

%% get_guard(Id) ->
%%     lists:keyfind(Id, #zs_war_guard.id, get(guard_list)).

%% %% 更新守卫
%% update_guard(Guard = #zs_war_guard{id = Id}) ->
%%     send(all, all, 21413, {1, [Guard]}),
%%     put(guard_list, lists:keyreplace(Id, #zs_war_guard.id, get(guard_list), Guard)).

%% @doc 广播信息
send(RL, InUI, broadcast_and_top, Msg) ->
    send(RL, InUI, 12761, {[], ?say_channel_rumor_left_top, 0, Msg, date:unixtime()});
send(RL, InUI, broadcast, Msg) ->
    send(RL, InUI, 12761, {[], ?say_channel_rumor, 0, Msg, date:unixtime()});
send(all, InUI, Cmd, Data) ->
    do_send(get(role_list), InUI, proto_lib:pack(Cmd, Data));
send(RL, InUI, Cmd, Data) ->
    do_send(RL, InUI, proto_lib:pack(Cmd, Data)).
do_send([I | T], InUI, Bin) ->
    do_send(I, InUI, Bin),
    do_send(T, InUI, Bin);
do_send(#zs_war_role{pid = RolePid, in_ui = ?true}, ?true, Bin) when is_pid(RolePid) ->
    role:proxy_send(RolePid, Bin);
do_send(#zs_war_role{pid = RolePid}, all, Bin) when is_pid(RolePid) ->
    role:proxy_send(RolePid, Bin);
do_send(RolePid, _InUI, Bin) when is_pid(RolePid) ->
    role:proxy_send(RolePid, Bin);
do_send(_, _InUI, _Bin) ->
    ok.

%% 使用技能处理
use_skill(R = #zs_war_role{status = ?zs_war_role_status_combat}, _S, _Ext) ->
    send(R, all, 12741, {?T("战斗中，不能使用该技能")}),
    false;
use_skill(R = #zs_war_role{status = ?zs_war_role_status_stop}, _S, _Ext) ->
    send(R, all, 12741, {?T("眩晕中，不能使用该技能")}),
    false;
use_skill(R = #zs_war_role{skill_list = SkillList, pid = RolePid, status = ?zs_war_role_status_normal, start_time = StartTime}, Data = #zs_war_skill_data{id = Id, cd = CdTime, effect = Effect, loss = Loss, free = Free}, Ext) ->
    Now = date:unixtime(),
    case lists:keyfind(Id, 1, SkillList) of
        _ when StartTime > Now ->
            send(R, all, 12741, {?T("准备倒计时，不能使用技能")}),
            false;
        {Id, EndTime, _Num} when EndTime > Now ->
            send(R, all, 12741, {?T("技能冷却中")}),
            false;
        {Id, _EndTime, Num} ->
            case check_can_use_skill(Loss, Free, Num, Ext) of 
                {false, Reason} ->
                    send(R, all, 12741, {Reason}),
                    false;
                true ->
                    case do_use_skill(R, Now, Effect, Data) of
                        {ok, NewR} ->
                            case Loss of
                                [_ | _] when Num >= Free -> role:apply(async, RolePid, {zs_war, apply_use_skill, [Id]});
                                _ -> skip
                            end,
                            NewSkillList = lists:keyreplace(Id, 1, SkillList, {Id, Now + CdTime, Num + 1}),
                            send(R, all, 21420, {NewSkillList}),
                            update_and_push_role(NewR#zs_war_role{skill_list = NewSkillList}),
                            true;
                        _ -> false
                    end 
            end;
        _ ->
            ?ERR("角色[~ts]使用技能~w 不存在", [R#zs_war_role.name, Id]),
            false
    end;
use_skill(_R, _SkillData, _Ext) ->
    ?ERR("使用技能失败:~w", [_SkillData]),
    false.
check_can_use_skill(_, Free, Num, _Ext) when Free > Num ->
    true;
check_can_use_skill([], _Free, _Num, _Ext) ->
    true;
check_can_use_skill([{?assets_gold, NeedGold} | T], Free, Num, Ext) ->
    case maps:get(gold, Ext, 0) >= NeedGold of
        true -> check_can_use_skill(T, Free, Num, Ext);
        _ -> {false, ?T("钻石不足")}
    end;
check_can_use_skill([{?assets_red_gold_or_gold, NeedGold} | T], Free, Num, Ext) ->
    case maps:get(gold, Ext, 0) + maps:get(red_gold, Ext, 0) >= NeedGold of
        true -> check_can_use_skill(T, Free, Num, Ext);
        _ -> {false, ?T("钻石不足")}
    end;
check_can_use_skill([{?assets_coin, NeedCoin} | T], Free, Num, Ext) ->
    case maps:get(coin, Ext, 0) >= NeedCoin of
        true -> check_can_use_skill(T, Free, Num, Ext);
        _ -> {false, ?T("金币不足")}
    end.
do_use_skill(R = #zs_war_role{id = RoleId, skill_effect = SkillEffect, combat_cd_time = ComTime, start_time = StartTime, move_cd_time = MoveCd}, Now, [{upspeed, Time}], #zs_war_skill_data{name = SkillName}) ->
    NewR = R#zs_war_role{combat_cd_time = max(ComTime, Now + Time), move_cd_time = max(StartTime, min(MoveCd, Now)), skill_effect = [?zs_war_skill_eff_upspeed | lists:delete(?zs_war_skill_eff_upspeed, SkillEffect)]},
    erlang:send_after(Time * 1000, self(), {del_skill_effect, RoleId, ?zs_war_skill_eff_upspeed}),
    send(R, all, 12741, {color:msg(?T("你使用了~ts技能  "), [{binary, SkillName}])}),
    {ok, NewR};
do_use_skill(R = #zs_war_role{id = RoleId, skill_effect = SkillEffect}, _Now, [{def, Time}], #zs_war_skill_data{name = SkillName}) ->
    NewR = R#zs_war_role{skill_effect = [?zs_war_skill_eff_def | lists:delete(?zs_war_skill_eff_def, SkillEffect)]},
    erlang:send_after(Time * 1000, self(), {del_skill_effect, RoleId, ?zs_war_skill_eff_def}),
    send(R, all, 12741, {color:msg(?T("你使用了~ts技能  "), [{binary, SkillName}])}),
    {ok, NewR};
do_use_skill(R = #zs_war_role{id = RoleId, camp = Camp, pos_x = PosX, name = Name}, _Now, [{stop, Time, HitRatio}], #zs_war_skill_data{name = _SkillName}) ->
    case [{pos_distance(Camp, PosX, PosX2), R1} || R1 = #zs_war_role{camp = Camp2, pos_x = PosX2, status = ?zs_war_role_status_normal} <- get(role_list), Camp =/= Camp2, pos_distance(Camp, PosX, PosX2) > 0] of
        L0 = [_ | _] ->
            L1 = [{N,_} | _] = util:keys_sort([{asc,1}], L0),
            L2 = [R1 || {N2, R1} <- L1, N2 =:= N],
            R2 = #zs_war_role{id = RoleId2, skill_effect = SkillEffect2, name = Name2} = util:rand_list(L2),
            case lists:member(?zs_war_skill_eff_def, SkillEffect2) of
                true ->
                    send(R, all, 12741, {color:msg(?T("成功击晕前方的~ts"), [{name,RoleId2,Name2}])}),
                    send(R2, ?true, 12741, {color:msg(?T("成功抵御前方~ts的眩晕攻击"), [{name, RoleId, Name}])});
                _ ->
                    case util:rand(1, 1000) =< HitRatio of
                        true ->
                            send(R, all, 12741, {color:msg(?T("成功击晕前方的~ts"), [{name,RoleId2,Name2}])}),
                            erlang:send_after(Time * 1000, self(), {del_skill_effect, RoleId2, ?zs_war_skill_eff_stop}),
                            update_and_push_role(R2#zs_war_role{status = ?zs_war_role_status_stop, skill_effect = [?zs_war_skill_eff_stop | lists:delete(?zs_war_skill_eff_upspeed, SkillEffect2)]}),
                            send(R2, ?true, 12741, {color:msg(?T("受到前方~ts的眩晕攻击"), [{name, RoleId, Name}])});
                        _ ->
                            send(R, all, 12741, {color:msg(?T("~ts凭借飘逸的走位躲过了你的眩晕攻击"), [{name, RoleId2, Name2}])})
                    end
            end;
        _ ->
            send(R, all, 12741, {?T("本次攻击落空，前方没有目标")})
    end,
    {ok, R};
do_use_skill(_R, _Now, _Eff, _SData) ->
    ?ERR("~ts 技能效果不能处理:~w", [_R#zs_war_role.name, _Eff]).

%% @doc 移动匹配处理
move_match(Now) ->
    case [R || R = #zs_war_role{status = ?zs_war_role_status_normal} <- get(role_list)] of
        [] -> skip;
        RL ->
            {UpdateRL, MoveRL, CombatRL} = do_move_match(RL, Now, [], [], []),
            update_and_push_role(UpdateRL, 2),
            update_role(MoveRL),
            case UpdateRL of
                [] -> skip;
                _ -> send(all, ?true, 21412, pack_21412())
            end,
            case MoveRL of
                [] -> skip;
                _ -> send(all, ?true, 21411, {MoveRL})
            end,
            do_combat(CombatRL)
    end.
do_move_match([], _Now, UpdateRL, MoveRL, CombatRL) ->
    {UpdateRL, MoveRL, CombatRL};
do_move_match([R = #zs_war_role{id = RoleId1, camp = Camp, pos_x = PosX, pos_y = PosY, move_num = MoveNum, score = Score, skill_effect = SkillEffect} | T], Now, UpdateRL, MoveRL, CombatRL) ->
    case do_match(R, T, Now) of
        skip ->
            do_move_match(T, Now, UpdateRL, MoveRL, CombatRL);
        relive -> %% 复活点
            AddScore = check_score(move, MoveNum, get_score(4)),
            NewR = R#zs_war_role{pos_x = start_pos_x(Camp), pos_y = start_pos_y(PosY), move_num = MoveNum + 1, score = Score + AddScore},
            update_and_push_role(NewR, 2),
            add_camp_score(move, NewR, 4, AddScore),
            guard_hurt(NewR, zs_war_data:combat_hurt({get(group), 4})),
            notice_score(move, NewR, AddScore, zs_war_data:combat_hurt({get(group), 4})),
            %% combat_notice(NewR, relive),
            do_move_match(T, Now, UpdateRL, MoveRL, CombatRL);
        move -> %% 常规移动
            MoveTime = util:if_true(lists:member(?zs_war_skill_eff_upspeed, SkillEffect), ?zs_war_move_upspeed_timeout, ?zs_war_move_timeout),
            NewR = R#zs_war_role{pos_x = next_pos_x(PosX, Camp), move_cd_time = Now + MoveTime},
            update_role(NewR),
            do_move_match(T, Now, UpdateRL, [NewR | MoveRL], CombatRL);
        {pk, R2 = #zs_war_role{id = RoleId2}} -> %% 与对方PK
            NewR = R#zs_war_role{status = ?zs_war_role_status_combat, combat_role_id = RoleId2},
            NewR2 = R2#zs_war_role{status = ?zs_war_role_status_combat, combat_role_id = RoleId1},
            do_move_match(lists:keydelete(R2#zs_war_role.id, #zs_war_role.id, T), Now, [NewR, NewR2 | UpdateRL], MoveRL, [{NewR, NewR2} | CombatRL])
    end.
%% 匹配处理
do_match(#zs_war_role{pos_x = ?zs_war_a_pos_x_start, camp = ?zs_war_camp_a, move_cd_time = Time}, _T, Now) ->
    util:if_true(Now >= Time, move, skip);
do_match(#zs_war_role{pos_x = ?zs_war_b_pos_x_start, camp = ?zs_war_camp_b, move_cd_time = Time}, _T, Now) ->
    util:if_true(Now >= Time, move, skip);
do_match(#zs_war_role{pos_x = ?zs_war_a_pos_x_end, camp = ?zs_war_camp_a, move_cd_time = Time}, _T, Now) ->
    util:if_true(Now >= Time, relive, skip);
do_match(#zs_war_role{pos_x = ?zs_war_b_pos_x_end, camp = ?zs_war_camp_b, move_cd_time = Time}, _T, Now) ->
    util:if_true(Now >= Time, relive, skip);
do_match(#zs_war_role{move_cd_time = Time, combat_cd_time = ComTime}, _T, Now) when Now < ComTime ->
    util:if_true(Time > Now, skip, move);
do_match(#zs_war_role{id = RoleId, camp = Camp, pos_x = PosX, move_cd_time = Time, combat_role_id = LastRoleId}, T, Now)  ->
    NextPosX = next_pos_x(PosX, Camp),
    StartPosX = util:if_true(Camp =:= ?zs_war_camp_a, ?zs_war_a_pos_x_start, ?zs_war_b_pos_x_start),
    case [R || R = #zs_war_role{camp = Camp2, pos_x = PosX2, combat_cd_time = ComTime} <- T, Camp2 =/= Camp, PosX2 =/= StartPosX, (PosX =:= PosX2 orelse NextPosX =:= PosX2), Now >= ComTime] of
        L = [_ | _] ->
            case [R || R <- L, R#zs_war_role.id =/= LastRoleId] of
                L1 = [_ | _] -> {pk, util:rand_list(L1)};
                _ when Now < Time -> skip;
                _ -> %% 就上次对战的人了 先清了状态 下次匹配就进入战斗
                    self() ! {clear_combat, RoleId, LastRoleId},
                    util:if_true(Time > Now, skip, move)
            end;
        _ when Now >= Time -> move;
        _ -> skip
    end.

%% 对方阵营
enemy_camp(?zs_war_camp_a) -> ?zs_war_camp_b;
enemy_camp(?zs_war_camp_b) -> ?zs_war_camp_a.

%% 获取复活开始点
start_pos_x(?zs_war_camp_a) -> ?zs_war_a_pos_x_start;
start_pos_x(?zs_war_camp_b) -> ?zs_war_b_pos_x_start.

%% 获取复活点Y
start_pos_y(_PosY) -> util:rand_list(?zs_war_pos_y_list).

%% 下一步
next_pos_x(PosX, ?zs_war_camp_a) -> min(PosX + ?zs_war_move_pos, ?zs_war_a_pos_x_end);
next_pos_x(PosX, ?zs_war_camp_b) -> max(PosX - ?zs_war_move_pos, ?zs_war_b_pos_x_end).

%% 前方格子距离
pos_distance(?zs_war_camp_a, PosX1, PosX2) -> PosX2 - PosX1;
pos_distance(?zs_war_camp_b, PosX1, PosX2) -> PosX1 - PosX2.

%% 阵营名称
camp_name(?zs_war_camp_a) -> ?T("宙斯");
camp_name(?zs_war_camp_b) -> ?T("炎魔").

%% 阵营色码
camp_color(?zs_war_camp_a) -> godwar_team1;
camp_color(?zs_war_camp_b) -> godwar_team2.

%% 获取积分
get_score(Type) -> zs_war_data:get_score({get(group), Type}).

%% 判断是否获得积分
check_score(move, Num, AddScore) ->
    util:if_true(Num >= zs_war_data:get_const(move_reward_times), 0, AddScore);
check_score(combat, Num, AddScore) ->
    util:if_true(Num >= zs_war_data:get_const(reward_times), 0, AddScore).

%% 积分提示
%% notice_score(_Flag, _R, 0, 0) ->
%%     ok;
%% notice_score(_Flag, R = #zs_war_role{camp = Camp}, 0, Hurt) ->
%%     send(R, ?true, 12741, {util:fbin(?T("对~ts造成~w点伤害"), [camp_name(enemy_camp(Camp)), Hurt])});
%% notice_score(_Flag, R = #zs_war_role{camp = _Camp}, AddScore, 0) ->
%%     send(R, ?true, 12741, {util:fbin(?T("获得~w点战场积分"), [AddScore])});
%% notice_score(_Flag, R = #zs_war_role{camp = Camp}, AddScore, Hurt) ->
%%     send(R, ?true, 12741, {util:fbin(?T("获得~w点战场积分，对~ts造成~w点伤害"), [AddScore, camp_name(enemy_camp(Camp)), Hurt])});
notice_score(_Flag, _R, _AddScore, _Hurt) ->
    ok.

%% 增加阵营积分
add_camp_score(combat, R = #zs_war_role{}, Type, AddScore = 0) ->
    acc_items(R, Type, AddScore),
    ok;
    %% send(R, ?true, 12741, {util:fbin(?T("每场活动前~w次战斗才可获得奖励"), [zs_war_data:get_const(reward_times)])});
add_camp_score(move, R = #zs_war_role{}, _Type, _AddScore = 0) ->
    send(R, ?true, 12741, {util:fbin(?T("达阵~w次后无法获得荣誉积分"), [zs_war_data:get_const(move_reward_times)])});
add_camp_score(Flag, R = #zs_war_role{camp = Camp}, Type, AddScore) ->
    acc_items(R, Type, AddScore),
    add_camp_score(Flag, Camp, Type, AddScore);
add_camp_score(_Flag, Camp, _Type, AddScore) ->
    put({score, Camp}, get({score, Camp}) + AddScore).

%% @doc 累计奖励
acc_items(R, 4, AddScore) ->
    send(R, ?true, 12741, {util:fbin(?T("达阵成功，荣誉积分+~w"), [AddScore])});
acc_items(R = #zs_war_role{items = Items, pid = RolePid, is_robot = ?false}, Type, AddScore) when is_pid(RolePid) ->
    AddItems0 = case AddScore of 
        0 -> zs_war_data:combat_items2({get(group), Type});
        _ -> zs_war_data:combat_items1({get(group), Type})
    end,
    AddItems = [{Bid,Num} || {Bid,Num} <- AddItems0],
    NewItems = item_lib:merge(AddItems, Items),
    role:apply(async, RolePid, {zs_war, apply_reward, [#{type=>Type, add_score => AddScore, group=>get(group), items=>AddItems0}]}),
    update_role(R#zs_war_role{items = NewItems});
acc_items(_R, _Type, _AddScore) ->
    ok.

%% @打包协议
pack_21412() ->
    {get({score, ?zs_war_camp_a}), get({score, ?zs_war_camp_b}), get(group), get(zone)}.

%% 阵营建筑伤害
guard_hurt(#zs_war_role{camp = _Camp}, _Hurt) ->
    ok.
    %% case get_guard(enemy_camp(Camp)) of 
    %%     Guard = #zs_war_guard{hp = Hp} when Hurt >= Hp -> %% 敌方守卫死亡 结束
    %%         self() ! {stop, guard_over},
    %%         update_guard(Guard#zs_war_guard{hp = max(0, Hp - Hurt)});
    %%     Guard = #zs_war_guard{hp = Hp} ->
    %%         update_guard(Guard#zs_war_guard{hp = max(0, Hp - Hurt)});
    %%     _ -> pass 
    %% end.

%% 阵营建筑差变化处理
guard_diff_hp_effect(Now) ->
    Score1 = get({score, ?zs_war_camp_a}),
    Score2 = get({score, ?zs_war_camp_b}),
    %% #zs_war_guard{hp = Hp1} = get_guard(?zs_war_camp_a),
    %% #zs_war_guard{hp = Hp2} = get_guard(?zs_war_camp_b),
    #zs_war_guard_data{diff_hp = DiffHp, time = Time, cd = Cd} = zs_war_data:get_guard({get(group), ?zs_war_camp_a}),
    case abs(Score1 - Score2) >= DiffHp of 
        true ->
            Camp = util:if_true(Score1 > Score2, ?zs_war_camp_b, ?zs_war_camp_a),
            case get({camp_effect, Camp}) of 
                E = #{role_id := RoleId, end_time := EndTime, buff_end_time := BuffEndTime} when EndTime > Now -> 
                    case BuffEndTime < Now andalso RoleId =/= null of 
                        true -> %% buff时间到期
                            put({camp_effect, Camp}, E#{role_id := null}),
                            R = get_role(RoleId),
                            NewR = calc_effect(R, Now),
                            update_and_push_role(NewR);
                        _ -> pass 
                    end;
                _E ->
                    case [R || R = #zs_war_role{camp = Camp1} <- get(role_list), Camp =:= Camp1] of  
                        [] -> pass;
                        RL ->
                            R = #zs_war_role{id = RoleId} = util:rand_list(RL),
                            put({camp_effect, Camp}, #{role_id => RoleId, buff_end_time => Now + Time, end_time => Now + Time + Cd}),
                            NewR = R#zs_war_role{effect = 9},
                            update_and_push_role(NewR),
                            combat_notice(R, camp_effect)
                    end
            end;
        _ -> pass 
    end.

%% @doc 发起战斗处理 {#zs_war_role{}, #zs_war_role{}}
do_combat([]) ->
    ok;
do_combat([{#zs_war_role{id = RoleId1, is_robot = ?true}, #zs_war_role{id = RoleId2, is_robot = ?true}} | T]) -> %% 机器人对战机器人
    erlang:send_after(util:rand(30000, 100000), self(), {combat_over, RoleId1, RoleId2, #combat_result{result = util:rand_list([?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE])}}),
    do_combat(T);
do_combat([{R1 = #zs_war_role{id = Rid1, name = Name1, camp = Camp1}, R2 = #zs_war_role{id = Rid2, name = Name2, camp = Camp2}} | T]) ->
    send(R1, ?true, 12741, {color:msg(?T("遭遇~ts"), [{name, Rid2, Name2}])}),
    send(R2, ?true, 12741, {color:msg(?T("遭遇~ts"), [{name, Rid1, Name1}])}),
    Ext = #{Camp1 => get({camp_effect, Camp1}), Camp2 => get({camp_effect, Camp2})},
    spawn(fun() -> zs_war:combat(R1, R2, Ext) end),
    do_combat(T).

%% @doc 战斗结束处理
%% 人与人战斗
combat_over(R1 = #zs_war_role{win = Win1, win_acc = WinAcc1, win_best = WinBest1, partner_hp = PartnerHp1, score = Score1, num = Num1}, R2 = #zs_war_role{lose = Lose2, lose_acc = LoseAcc2, camp = Camp2, score = Score2, win = Win2, win_acc = WinAcc2, num = Num2, pos_y = PosY2}, #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = AtkList}, Now) ->
    FirstFloodScore = util:if_true(get(first_kill) == undefined, zs_war_data:get_const(reward_firstblood), 0),
    AddScore1 = check_score(combat, Num1, get_score(1) + zs_war_data:cont_win_score({get(group),1, Win1 + 1}) + zs_war_data:cont_win_score({get(group),2,Win2}) + FirstFloodScore),
    AddScore2 = check_score(combat, Num2, get_score(2)),
    NewScore1 = Score1 + AddScore1,
    NewScore2 = Score2 + AddScore2,
    NewR1 = calc_effect(R1#zs_war_role{win = Win1 + 1, win_acc = WinAcc1 + 1, win_best = max(WinBest1, Win1+1), lose = 0, status = ?zs_war_role_status_normal, partner_hp = merge_hp(PartnerHp1, AtkList), score = NewScore1, combat_cd_time = Now + ?zs_war_combat_win_timeout, num = Num1 + 1}, Now),
    NewR2 = calc_effect(R2#zs_war_role{win = 0, lose = Lose2 + 1, lose_acc = LoseAcc2 + 1, status = die_status(R2), pos_x = start_pos_x(Camp2), pos_y = start_pos_y(PosY2), partner_hp = [], score = NewScore2, combat_cd_time = Now + ?zs_war_combat_lose_timeout, num = Num2 + 1}, Now),
    ?DEBUG("~ts win pk ~ts  AddScore: ~w : ~w", [R1#zs_war_role.name, R2#zs_war_role.name, AddScore1, AddScore2]),
    send(NewR1, all, 21425, {get(group), Num1 + 1, WinAcc1 + 1}),
    send(NewR2, all, 21425, {get(group), Num2 + 1, WinAcc2}),
    update_and_push_role([NewR1, NewR2], 2),
    add_camp_score(combat, NewR1, 1, AddScore1),
    add_camp_score(combat, NewR2, 2, AddScore2),
    guard_hurt(NewR1, zs_war_data:combat_hurt({get(group), 1}) + zs_war_data:buff_hurt({get(group), 1, Win1 + 1})),
    guard_hurt(NewR2, zs_war_data:combat_hurt({get(group), 2})),
    notice_score(win, NewR1, AddScore1, zs_war_data:combat_hurt({get(group), 1}) + zs_war_data:buff_hurt({get(group), 1, Win1 + 1})),
    notice_score(lose, NewR2, AddScore2, zs_war_data:combat_hurt({get(group), 2})),
    combat_notice(R1, R2);
combat_over(R1 = #zs_war_role{win = Win1, win_acc = WinAcc1, lose = Lose1, lose_acc = LoseAcc1, camp = Camp1, score = Score1, num = Num1, pos_y = PosY1}, R2 = #zs_war_role{win = Win2, win_acc = WinAcc2, win_best = WinBest2, partner_hp = PartnerHp2, score = Score2, num = Num2}, #combat_result{result = ?COMBAT_RESULT_LOSE, b_stat_info = DefList}, Now) ->
    FirstFloodScore = util:if_true(get(first_kill) == undefined, zs_war_data:get_const(reward_firstblood), 0),
    AddScore1 = check_score(combat, Num1, get_score(2)),
    AddScore2 = check_score(combat, Num2, get_score(1) + zs_war_data:cont_win_score({get(group), 1, Win2 + 1}) + zs_war_data:cont_win_score({get(group), 2, Win1}) + FirstFloodScore),
    NewScore1 = Score1 + AddScore1,
    NewScore2 = Score2 + AddScore2,
    NewR1 = calc_effect(R1#zs_war_role{win = 0, lose = Lose1 + 1, lose_acc = LoseAcc1 + 1, status = die_status(R1), pos_x = start_pos_x(Camp1), pos_y = start_pos_y(PosY1), partner_hp = [], score = NewScore1, combat_cd_time = Now + ?zs_war_combat_lose_timeout, num = Num1 + 1}, Now),
    NewR2 = calc_effect(R2#zs_war_role{win = Win2 + 1, win_acc = WinAcc2 + 1, win_best = max(WinBest2, Win2+1), lose = 0, status = ?zs_war_role_status_normal, partner_hp = merge_hp(PartnerHp2, DefList), score = NewScore2, combat_cd_time = Now + ?zs_war_combat_win_timeout, num = Num2 + 1}, Now),
    ?DEBUG("~ts pk win ~ts  AddScore: ~w : ~w", [R1#zs_war_role.name, R2#zs_war_role.name, AddScore1, AddScore2]),
    send(NewR1, all, 21425, {get(group), Num1 + 1, WinAcc1}),
    send(NewR2, all, 21425, {get(group), Num2 + 1, WinAcc2 + 1}),
    update_and_push_role([NewR1, NewR2], 2),
    add_camp_score(combat, NewR1, 2, AddScore1),
    add_camp_score(combat, NewR2, 1, AddScore2),
    guard_hurt(NewR1, zs_war_data:combat_hurt({get(group), 2})),
    guard_hurt(NewR2, zs_war_data:combat_hurt({get(group), 1}) + zs_war_data:buff_hurt({get(group), 1, Win2 + 1})),
    notice_score(lose, NewR1, AddScore1, zs_war_data:combat_hurt({get(group), 2})),
    notice_score(win, NewR2, AddScore2, zs_war_data:combat_hurt({get(group), 1}) + zs_war_data:buff_hurt({get(group), 1, Win1 + 1})),
    combat_notice(R2, R1);
combat_over(R1 = #zs_war_role{draw = Draw1, partner_hp = PartnerHp1, score = Score1, num = Num1, win_acc = WinAcc1}, R2 = #zs_war_role{draw = Draw2, partner_hp = PartnerHp2, score = Score2, num = Num2, win_acc = WinAcc2}, #combat_result{a_stat_info = AtkList, b_stat_info = DefList}, Now) ->
    AddScore1 = check_score(combat, Num1, get_score(3)),
    AddScore2 = check_score(combat, Num2, get_score(3)),
    NewScore1 = Score1 + AddScore1,
    NewScore2 = Score2 + AddScore2,
    NewR1 = R1#zs_war_role{draw = Draw1 + 1, status = ?zs_war_role_status_normal, partner_hp = merge_hp(PartnerHp1, AtkList), score = NewScore1, combat_cd_time = Now + ?zs_war_combat_lose_timeout, num = Num1 + 1},
    NewR2 = R2#zs_war_role{draw = Draw2 + 1, status = ?zs_war_role_status_normal, partner_hp = merge_hp(PartnerHp2, DefList), score = NewScore2, combat_cd_time = Now + ?zs_war_combat_lose_timeout, num = Num2 + 1},
    ?DEBUG("~ts pk draw ~ts  AddScore: ~w : ~w", [R1#zs_war_role.name, R2#zs_war_role.name, AddScore1, AddScore2]),
    send(NewR1, all, 21425, {get(group), Num1 + 1, WinAcc1}),
    send(NewR2, all, 21425, {get(group), Num2 + 1, WinAcc2}),
    update_and_push_role([NewR1, NewR2]),
    add_camp_score(combat, NewR1, 3, AddScore1),
    add_camp_score(combat, NewR2, 3, AddScore2),
    guard_hurt(NewR1, zs_war_data:combat_hurt({get(group), 3})),
    guard_hurt(NewR2, zs_war_data:combat_hurt({get(group), 3})),
    notice_score(draw, NewR1, AddScore1, zs_war_data:combat_hurt({get(group), 3})),
    notice_score(draw, NewR2, AddScore2, zs_war_data:combat_hurt({get(group), 3})).

%% 合并更新气血
merge_hp(HpList, L) ->
    Fun = fun(#{object_id := Id, hp := Hp, hp_max := MaxHp}, L1) -> lists:keystore(Id, 1, L1, {Id, util:ceil(Hp * 100 / MaxHp)}) end,
    L1 = lists:foldl(Fun, HpList, L),
    case [1 || {_Id, Val} <- L1, Val > 0] of 
        [] -> [];
        _ -> L1 
    end.

%% 死亡状态处理
die_status(_) -> ?zs_war_role_status_normal.

%% 获取战斗效果
calc_effect(R = #zs_war_role{id = RoleId, camp = Camp, win = Win, lose = Lose}, Now) ->
    case get({camp_effect, Camp}) of 
        E = #{role_id := RoleId, buff_end_time := Time} when Time > Now andalso Win =:= 0 andalso Lose > 0 ->
            #zs_war_guard_data{cd = Cd} = zs_war_data:get_guard({get(group), Camp}),
            put({camp_effect, Camp}, E#{role_id := null, buff_end_time := Now, end_time := Now + Cd}),
            R#zs_war_role{effect = zs_war_data:buff_effect({get(group),1,Win}) + zs_war_data:buff_effect({get(group),2,Lose})};
        #{role_id := RoleId, buff_end_time := Time} when Time > Now ->
            R#zs_war_role{effect = 9};
        _ ->
            R#zs_war_role{effect = zs_war_data:buff_effect({get(group),1,Win}) + zs_war_data:buff_effect({get(group),2,Lose})} 
    end.

%% 公告处理
combat_notice(#zs_war_role{id = RoleId, name = Name, camp = Camp}, relive) ->
    Msg = case Camp of 
        ?zs_war_camp_a -> color:msg(?T("~ts阵营的~ts一路披荆斩棘，成功抵达敌方阵营，对炎魔之王造成了~ts点伤害！"), [{string, camp_color(Camp), camp_name(Camp)},{name,RoleId,Name},{green, zs_war_data:combat_hurt({get(group), 4})}]);
        _ -> color:msg(?T("~ts阵营的~ts突破重重阻碍，成功抵达敌方阵营，对宙斯造成了~ts点伤害！"), [{string, camp_color(Camp), camp_name(Camp)},{name,RoleId,Name},{godwar_score, zs_war_data:combat_hurt({get(group), 4})}])
    end,
    send(all, all, broadcast, Msg);
combat_notice(#zs_war_role{id = RoleId, name = Name, camp = Camp}, camp_effect) ->
    Msg = case Camp of 
        ?zs_war_camp_a -> color:msg(?T("一道雷电闪过！~ts获得了~ts，同时宙斯阵营全体获得强力效果加成，大家要小心了！"), [{name,RoleId,Name}, {string, camp_color(Camp), ?T("宙斯之力")}]);
        _ -> color:msg(?T("一阵火光冲天！~ts获得了~ts，同时炎魔阵营全体获得强力效果加成，大家要小心了！"), [{name,RoleId,Name}, {string, camp_color(Camp), ?T("炎魔之力")}])
    end,
    send(all, all, broadcast_and_top, Msg);
combat_notice(R1 = #zs_war_role{id = RoleId1 = {_, SrvId1}, face = Face1, name = Name1, camp = Camp1, win = Win1, num = Num1}, R2 = #zs_war_role{id = RoleId2 = {_, SrvId2}, pid = RolePid2, face = Face2, name = Name2, lose = Lose2, win = Win2}) ->
    role:apply(async, RolePid2, {zs_war, sync_formation, []}),
    case get(first_kill) of 
        undefined ->
            send(all, ?true, 21416, {1, Camp1, Face1, SrvId1, Name1, Face2, SrvId2, Name2}),
            Msg0 = color:msg(?T("~ts阵营的~ts率先击杀敌方的~ts，额外获得~ts积分奖励！"), [{string, camp_color(Camp1), camp_name(Camp1)}, {name, RoleId1, Name1},{name,RoleId2,Name2},{godwar_score,zs_war_data:get_const(reward_firstblood)}]),
            send(all, all, broadcast, Msg0),
            put(first_kill, RoleId1);
        _ -> pass 
    end,
    case zs_war_data:buff_msg({get(group),1,Win1 + 1}) of 
        undefined -> pass;
        Msg1 -> send(R1, ?true, 12741, {Msg1})
    end,
    case zs_war_data:buff_msg({get(group),2,Lose2 + 1}) of 
        undefined -> pass;
        Msg2 -> send(R2, ?true, 12741, {Msg2})
    end,
    Data1 = zs_war_data:cont_win_notice({get(group), 1, Win1 + 1}),
    case Data1 of 
        #{notice_type := NoticeType1} when NoticeType1 > 0 -> send(all, ?true, 21416, {NoticeType1, Camp1, Face1, SrvId1, Name1, Face2, SrvId2, Name2});
        _ -> pass
    end,
    case Data1 of
        #{msg1 := Msg1_1, msg2 := Msg1_2} when is_binary(Msg1_1) andalso Msg1_1 =/= <<>> ->
            Msg3 = case check_score(combat, Num1, zs_war_data:cont_win_score({get(group),1, Win1 + 1})) of 
                0 -> color:msg(Msg1_2, [{string,camp_color(Camp1),camp_name(Camp1)}, {name,RoleId1,Name1}, {string, godwar_score, Win1 + 1}]);
                AddScore1 -> color:msg(Msg1_1, [{string,camp_color(Camp1),camp_name(Camp1)}, {name,RoleId1,Name1}, {string, godwar_score, Win1 + 1},{string,godwar_score,AddScore1}])
            end,
            send(all, all, broadcast, Msg3);
        _ -> pass 
    end,
    Data2 = zs_war_data:cont_win_notice({get(group), 2, Win2}),
    case Data2 of 
        #{notice_type := NoticeType2} -> send(all, ?true, 21416, {NoticeType2, Camp1, Face1, SrvId1, Name1, Face2, SrvId2, Name2});
        _ -> pass
    end,
    case Data2 of
        #{msg1 := Msg2_1, msg2 := Msg2_2} when is_binary(Msg2_1) andalso Msg2_1 =/= <<>> ->
            Msg4 = case check_score(combat, Num1, zs_war_data:cont_win_score({get(group),2, Win2})) of 
                0 -> color:msg(Msg2_2, [{string,camp_color(Camp1),camp_name(Camp1)}, {name,RoleId1,Name1}, {name, RoleId2, Name2}]);
                AddScore2 -> color:msg(Msg2_1, [{string,camp_color(Camp1),camp_name(Camp1)}, {name,RoleId1,Name1}, {name, RoleId2, Name2},{string,godwar_score,AddScore2}])
            end,
            send(all, all, broadcast, Msg4);
        _ -> pass 
    end,
    GroupData = zs_war_data:group_data(get(group)),
    case zs_war_data:get_const(news_kill) =:= Win1 + 1 of 
        true ->
            Msg5 = color:msg(?T("~ts在~ts-~ts等级段第~ts ~ts中大杀四方！他的名字已响彻整个众神战场！"), [{name,RoleId1,Name1},{string,godwar_score,maps:get(min_lev,GroupData)},{string,godwar_score,maps:get(max_lev,GroupData)},{string,godwar_score,get(zone)},{string, red, maps:get(name,GroupData)}]),
            send(all, all, broadcast_and_top, Msg5);
        _ -> pass 
    end;
combat_notice(_R, _Ext) ->
    ok.

%% 奖励处理
reward() ->
    Score1 = get({score, ?zs_war_camp_a}),
    Score2 = get({score, ?zs_war_camp_b}),
    Ret =
    if
        Score1 > Score2 -> ?zs_war_camp_a;
        Score1 < Score2 -> ?zs_war_camp_b;
        true -> 0
    end,
    ?INFO("众神战结果:group:~w zone:~w score_a:~w score_b:~w ret=~w", [get(group), get(zone), Score1, Score2, Ret]),
    RL = util:keys_sort([#zs_war_role.win_best, #zs_war_role.win_acc, #zs_war_role.score], get(role_list)),
    send_reward(RL, Ret, 1),
    send(all, all, 21415, {Ret, RL}),
    #{name := GroupName} = zs_war_data:group_data(get(group)),
    RL3 = [{name, RoleId, Name} || #zs_war_role{id = RoleId, name = Name} <- lists:sublist(RL, 3)],
    Msg = color:msg(?T("众神战场活动结束，恭喜~ts获得~ts第~ts战场前~ts名。"), [{list,RL3}, {red, GroupName}, {binary, get(zone)}, {binary,length(RL3)}]),
    notice:broadcast(world, undefined, rumor, Msg),
    ok.
send_reward([], _Ret, _Rank) ->
    ok;
send_reward([#zs_war_role{id = RoleId, name = Name, camp = Camp, win_acc = WinAcc, lose_acc = LoseAcc, win_best = WinBest, score = Score, is_robot = ?false} | T], Ret, Rank) ->
    ?INFO("角色[~ts]信息group:~w zone:~w camp:~w rank:~w score:~w win_acc:~w win_best:~w lose_acc:~w", [Name, get(group), get(zone), Camp, Rank, Score, WinAcc, WinBest, LoseAcc]),
    Data = zs_war_data:rank_items({get(group), Rank}),
    ScoreRatio = maps:get(ratio, Data, 100),
    RankItems0 = maps:get(items, Data, []),
    AssetsVal = round(Score * ScoreRatio / 1000),
    RankItems = [{zs_war_data:get_const(reward_type), AssetsVal} | RankItems0],
    mail:send(RoleId, {?T("众神战场个人奖励"), util:fbin(?T("亲爱的冒险者大人：\n恭喜您在本次中众神战场中获得了第~w名的积分排名成绩，下次继续加油呢\n这是您的奖励，请注意查收哦"), [Rank]), [], RankItems, ?mail_remark_zs_war}),
    GroupData = zs_war_data:group_data(get(group)),
    case Ret of
        0 -> 
            mail:send(RoleId, {?T("众神战场阵营奖励"), util:fbin(?T("亲爱的冒险者大人：\n在众神战场活动中，您所在的~ts阵营与对方阵营打成了平手，下次再加把劲哦,\n这是您在众神战场活动中获得的奖励，请注意查收哦"), [camp_name(Camp)]), [], maps:get(draw_items, GroupData, []), ?mail_remark_zs_war});
        Camp ->
            mail:send(RoleId, {?T("众神战场阵营奖励"), util:fbin(?T("亲爱的冒险者大人：\n在众神战场活动中，恭喜您所在的~ts阵营获得了胜利\n这是您在众神战场活动中获得的奖励，请注意查收哦"), [camp_name(Camp)]), [], maps:get(win_items, GroupData, []), ?mail_remark_zs_war});
        _ -> 
            mail:send(RoleId, {?T("众神战场阵营奖励"), util:fbin(?T("亲爱的冒险者大人：\n这是您在众神战场活动中获得的奖励，请注意查收哦"), []), [], maps:get(lose_items, GroupData, []), ?mail_remark_zs_war})
    end,
    send_reward(T, Ret, Rank + 1);
send_reward([_ | T], Ret, Rank) ->
    send_reward(T, Ret, Rank + 1).

