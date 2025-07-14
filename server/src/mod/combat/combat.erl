%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 15. 十二月 2016 17:12
%%%-------------------------------------------------------------------
-module(combat).

-behaviour(gen_fsm).

%% API
-export([start/1, stop/2]).

%% gen_fsm callbacks
-export([init/1,
    handle_event/3,
    handle_sync_event/4,
    handle_info/3,
    terminate/3,
    code_change/4]).

-export([in_init/2, in_ready/2, in_action/2, in_play/2, in_round_begin_play/2,
        in_load_map/2, in_drama/2, in_end/2, in_select_buff/2]).

-export([send_info/4, timeout/1]).

-export([take_ready/2, play_over/2, quit_combat/2, quit_combat2/2, skip_combat_sync/1
    ,disconnect/1, role_login/1
    ,round_begin_play_over/2, finish_load_map/2
    ,drama_finish/3, take_ready_when_reconnect/2
    ,notify_all/2, backstage/2, watch_combat/5
    ,quit_watch_combat/1, quit_watch_combat/2
    ,skip_combat/1
    ,makesure_packet/2
    ,makesure_packet/3

    ]).
-export([gm_set_no_cd/2]).
-export([pack_send/4, role_apply/3]).

-include("combat.hrl").
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("assets.hrl").
-include("unit.hrl").
-include("formation.hrl").
-include("link.hrl").
-include("role_misc.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%%--------------------------------------------------------------------
%% @doc
%% Creates a gen_fsm process which calls Module:init/1 to
%% initialize. To ensure a synchronized start-up procedure, this
%% function does not return until Module:init/1 has returned.
%%
%% @end
%%--------------------------------------------------------------------
-spec(start(#combat{}) -> {ok, pid()} | ignore | {error, Reason :: term()}).
start(Combat = #combat{attack_list = AttackList, defend_list = DefendList}) ->
    Types = [?FIGHT_TYPE_HALLOWS, ?FIGHT_TYPE_SPRITE, ?FIGHT_TYPE_SYS],
    case [O || O = #fight_object{object_type = ObjectType} <- AttackList, not lists:member(ObjectType, Types)] of
        [] ->
            {false, ?T("进攻目标不能为空")};
        _ ->
            case [O || O = #fight_object{object_type = ObjectType} <- DefendList, not lists:member(ObjectType, Types)] of
                [] ->
                    {false, ?T("防守目标不能为空")};
                _ ->
                    gen_fsm:start(?MODULE, Combat, []) 
            end 
    end.

%% 准备
take_ready(CombatPid, Rid) ->
    gen_fsm:send_event(CombatPid, {take_ready, Rid}).

take_ready_when_reconnect(CombatPid, Rid) ->
    gen_fsm:send_event(CombatPid, {take_ready_when_reconnect, Rid}).

%% 完成加载地图
finish_load_map(CombatPid, Rid) ->
    gen_fsm:send_event(CombatPid, {load_map_finish, Rid}).

%% 完成剧情
drama_finish(CombatPid, Rid, DramaId) ->
    gen_fsm:send_event(CombatPid, {drama_finish, Rid, DramaId}).

%% 客户端完成播放
play_over(CombatPid, Rid) ->
    gen_fsm:send_event(CombatPid, {play_over, Rid}).

%% 回合开始的播报播完
round_begin_play_over(CombatPid, Rid) ->
    gen_fsm:send_event(CombatPid, {round_begin_play_over, Rid}).


send_info(CombatPid, M, F, A) ->
    CombatPid ! {do_fun, M, F, A}.

timeout(CombatPid) ->
    gen_fsm:send_event(CombatPid, timeout).

%% 退出战斗
quit_combat(CombatPid, Rid) ->
    gen_fsm:sync_send_all_state_event(CombatPid, {quit_combat, Rid}).

%% 退出战斗
quit_combat2(CombatPid, Rid) ->
    gen_fsm:sync_send_all_state_event(CombatPid, {quit_combat2, Rid}).

%% 同步判断跳过战斗
skip_combat_sync(CombatPid) ->
    gen_fsm:sync_send_all_state_event(CombatPid, skip_combat_sync).

%% 跳过战斗
skip_combat(CombatPid) ->
    CombatPid ! {skip_combat}.

%% 掉线
disconnect(Role = #role{combat_pid = CombatPid, id = Rid}) ->
    case util:is_process_alive(CombatPid) of
        true ->
            ?COMBAT_INFO("role disconnect ~w,~w",[CombatPid, Rid]),
            gen_fsm:send_all_state_event(CombatPid, {role_disconnect, Rid}),
            {ok, Role};
        false ->
            {ok, Role#role{combat_pid = 0, status = ?status_normal}}
    end.

%% 切入后台
backstage(Role = #role{combat_pid = CombatPid, id = Rid, play_speed = PlaySpeed}, Status) ->
    case util:is_process_alive(CombatPid) of
        true ->
            ?COMBAT_INFO("role backstage ~w,~w,~w",[CombatPid, Rid, Status]),
            ConnPid = role_lib:get_conn_pid(Role),
            gen_fsm:send_all_state_event(CombatPid, {backstage, Rid, Status, ConnPid, PlaySpeed}),
            {ok, Role};
        false ->
            {ok, Role#role{combat_pid = 0, status = ?status_normal}}
    end.

%% 重连
role_login(#role{combat_pid = CombatPid, id = Rid, misc = Misc, play_speed = PlaySpeed} = Role) ->
    case util:is_process_alive(CombatPid) of
        true ->
            ConnPid = role_lib:get_conn_pid(Role),
            gen_fsm:send_all_state_event(CombatPid, {role_login, Rid, ConnPid, PlaySpeed}),
            {ok, Role};
        false ->
            case Misc of
                #role_misc{combat_watch_pid = WatchCombatPid} when is_pid(WatchCombatPid) ->
                    {ok, Role#role{combat_pid = 0, status = ?status_normal, misc = Misc#role_misc{combat_watch_pid = 0}}};
                _ ->
                    {ok, Role#role{combat_pid = 0, status = ?status_normal}}
            end
    end.

%% 结束战斗
-spec stop(#role{} | pid(), win | loss | stop) -> ok.
stop(#role{combat_pid = CombatPid}, Ret) -> stop(CombatPid, Ret);
stop(CombatPid, Ret) when is_pid(CombatPid) -> CombatPid ! Ret;
stop(_, _) -> ok.

watch_combat(CombatPid, RoleId, RolePid, RoleConnPid, PlaySpeed) ->
    gen_fsm:send_all_state_event(CombatPid, {watch_combat, RoleId, RolePid, RoleConnPid, PlaySpeed}).

quit_watch_combat(#role{combat_pid = CombatPid, id = RoleId}) when is_pid(CombatPid) ->
    quit_watch_combat(CombatPid, RoleId);
quit_watch_combat(#role{misc = #role_misc{combat_watch_pid = CombatPid}, id = RoleId}) when is_pid(CombatPid) ->
    quit_watch_combat(CombatPid, RoleId);
quit_watch_combat(_Role) -> ok.
quit_watch_combat(CombatPid, RoleId) ->
    gen_fsm:send_all_state_event(CombatPid, {quit_watch_combat, RoleId}).

%% GM 设置无CD
gm_set_no_cd(CombatPid, IsNoCd) ->
    gen_fsm:send_all_state_event(CombatPid, {set_no_cd, IsNoCd}).

%%%===================================================================
%%% gen_fsm callbacks
%%%===================================================================

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Whenever a gen_fsm is started using gen_fsm:start/[3,4] or
%% gen_fsm:start_link/[3,4], this function is called by the new
%% process to initialize.
%%
%% @end
%%--------------------------------------------------------------------
init(Combat) ->
    {ok, in_init, Combat, 1}.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% There should be one instance of this function for each possible
%% state name. Whenever a gen_fsm receives an event sent using
%% gen_fsm:send_event/2, the instance of this function with the same
%% name as the current state name StateName is called to handle
%% the event. It is also called if a timeout occurs.
%%
%% @end
%%--------------------------------------------------------------------

%% 战斗进程状态变化
%%  in_init -> in_load_map -> [in_drama] -> in_ready -> in_round_begin_play -> in_action ->
%% in_play -> in_action -> in_play -> ... -> in_wait_for_revive -> combat_end

in_init(timeout, Combat = #combat{type = CombatType, attack_list = AttackList,
    defend_list = DefendList, on_combat_begin = OnCombatBegin, combat_roles = Roles, ext_args = ExtArgs}) ->
    sys_env:update_counter(combat_num, 1),
    [put(conn_pid, ConnPid) || #combat_role{conn_pid = ConnPid} <- Roles],
    case all_enter(Combat) of
        {false, Reason} ->
            notify_all(Roles, proto_lib:pack(12741, {Reason})),
            {stop, normal, Combat};
        {ok, Combat1} ->
            %% ?DEBUG("阵容A:~w   阵容B:~w", [AttackList, DefendList]),
            combat_util:prepare(Combat1, AttackList, DefendList),
            %% 执行回调函数
            on_combat_begin(OnCombatBegin),
            %% 保存战斗阵容，下次进行同类型的战斗时返回给客户端
            combat_begin_notify(Combat1),
            %% 到了结束时间战斗结束
            case list_util:keyfind(combat_end_time, ExtArgs, combat_type_data:max_time(CombatType)) of
                0 -> ok;
                EndTime ->
                    erlang:send_after(EndTime * 1000, self(), combat_timeout)
            end,
            continue(in_load_map, Combat1#combat{end_time = end_time(CombatType),
                round_countdown = combat_type_data:action_time(CombatType),
                combat_roles = combat_util:set_combat_group(Combat1, Combat1#combat.combat_roles),
                begin_time = date:unixtime()
            }, load_map_timeout(Combat1))
    end.

%% .................. in_load_map .....................
%% 掉线了才会触发这个超时
in_load_map(timeout, Combat = #combat{}) ->
    ?COMBAT_INFO("in load map timeout", []),
    notify_load_fight_object(Combat),
    case check_need_select_buff(Combat) of 
        {true, NewCombat, Timeout} ->
            continue(in_select_buff, NewCombat, Timeout);
        _ ->
            continue(in_ready, Combat, ready_timeout(Combat)) 
    end;

%%
in_load_map({load_map_finish, Rid}, Combat = #combat{}) ->
    ?COMBAT_INFO("load map finish ~w",[Rid]),
    Combat1 = combat_util:load_map(Rid, Combat),
    case combat_util:is_map_all_load(Combat1) of
        true ->
            case combat_drama:handle(Combat, in_ready) of
                {ok, NewCombat} ->
                    Timeout = combat_drama:time_left(NewCombat),
                    continue(in_drama, NewCombat, Timeout);
                _ ->
                    notify_load_fight_object(Combat),
                    continue(in_load_map, Combat1, 1)
            end;
        false ->
            continue(in_load_map, Combat1, 0)
    end;

in_load_map({take_ready_when_reconnect, _Rid}, Combat) ->
    ?COMBAT_INFO("take ready when reconnect in load map ~w", [_Rid]),
    next_round_begin(Combat);

in_load_map(_Msg, Combat) ->
    ?COMBAT_INFO("other msg when in load map ~w", [_Msg]),
    continue(in_load_map, Combat, 0).


%%%%%%%%%%%%%% in_drama%%%%%%%%%%%%%%%%%%%%%
in_drama(timeout, Combat = #combat{combat_drama = #combat_drama{next = stop, winner = Winner, id = _Rid}}) ->
    ?DEBUG("[~w] ==== 剧情超时 ==== ", [_Rid]),
    stop_combat_end(Combat, Winner);

in_drama(timeout, Combat = #combat{combat_drama = CombatDrama = #combat_drama{next = Next, timeout = Timeout, play_list = PlayL, id = _Rid}}) ->
    NewCombatDrama =
        case PlayL of
            [_DramaId | Rest] ->
                ?DEBUG("[~w] ==== 剧情[id:~w]超时[Next:~w][timeout:~w] ==== ", [_Rid, _DramaId, Next, Timeout]),
                CombatDrama#combat_drama{play_list = Rest, guide_list = []};
            _ ->
                ?DEBUG("[~w] ==== 剧情超时[Next:~w][timeout:~w] ==== ", [_Rid, Next, Timeout]),
                CombatDrama#combat_drama{play_list = [], guide_list = []}
        end,
    case Next of
        in_ready ->
            notify_load_fight_object(Combat);
        _ -> ok
    end,
    continue(Next, Combat#combat{combat_drama = NewCombatDrama}, Timeout);

in_drama({drama_finish, Rid, DramaId}, Combat) ->
    ?COMBAT_INFO("drama finish ~w,~w",[Rid, DramaId]),
    case combat_drama:finish(Combat, Rid, DramaId) of
        {next, in_ready, Timeout, NewCombat} ->
            ?DEBUG("[~w]剧情播放完成，开始战斗:~w", [Rid, DramaId]),
            notify_load_fight_object(NewCombat),
            continue(in_ready, NewCombat, Timeout);
        {next, in_round_begin_play, _Timeout, NewCombat} ->
            ?DEBUG("[~w]剧情播放完成，开始战斗:~w", [Rid, DramaId]),
            continue(in_round_begin_play, NewCombat, 1);
        {next, Next, Timeout, NewCombat} ->
            ?DEBUG("[~w]剧情播放完成，继续战斗:~w, Next:~w, Timeout:~w", [Rid, DramaId, Next, Timeout]),
            continue(Next, NewCombat, Timeout);
        {stop, NewCombat = #combat{combat_drama = #combat_drama{winner = Winner}}} ->
            ?DEBUG("[~w]剧情播放完成，停止战斗:~w", [Rid, DramaId]),
            stop_combat_end(NewCombat, Winner)
    end;

in_drama({take_ready_when_reconnect, Rid}, Combat = #combat{combat_roles = Roles , combat_drama = #combat_drama{next = Next}}) ->
    ?COMBAT_INFO("take ready when reconnect in drama ~w,next state ~w",[Rid, Next]),
    combat_drama:push_guide(Rid, Combat),
    case Next of
        in_round_begin_play->
            case combat_dict:last_round_begin_notify() of
                undefined ->
                    %% 到这一步肯定是出错了
                    ?ERR("take ready in drama ~w",[Rid]),
                    next_round_begin(Combat);
                Notify ->
                    Packet = proto_lib:pack(20002, Notify),
                    notify_all(Roles, Packet)
            end;
        _ -> ok
    end,
    Timeout = combat_drama:time_left(Combat),
    continue(in_drama, Combat, Timeout);

in_drama(_Msg, Combat) ->
    Timeout = combat_drama:time_left(Combat),
    ?COMBAT_INFO("other msg when in drama ~w, timeout ~w", [_Msg, Timeout]),
    continue(in_drama, Combat, Timeout).

%% ......... in_select_buff .......

in_select_buff(timeout, Combat) ->
    ?COMBAT_INFO("select_buff timeout", []),
    combat_end(Combat, b_win);
in_select_buff(_Msg, Combat) ->
    ?COMBAT_INFO("other msg when in select_buff ~w", [_Msg]),
    continue(in_select_buff, Combat, 0).

%% ......... in_ready .............

%% 暂停不处理任何协议
in_ready(_, Combat = #combat{is_pause = {_, _}}) ->
    continue(in_ready, Combat, infinity);

in_ready(timeout, Combat) ->
    ?DEBUG("timeout in ready",[]),
    Combat1 = set_offline_when_ready_timeout(Combat),
    next_round_begin(Combat1);

in_ready({take_ready, Rid}, Combat) ->
    ?COMBAT_INFO("take ready in ready ~w",[Rid]),
    Combat1 = combat_util:take_ready(Rid, Combat),
    case combat_util:is_all_ready(Combat1) of
        true ->
            combat_dict:save_wave_begin_time(),
            next_round_begin(Combat1);
        false ->
            continue(in_ready, Combat1, 0)
    end;

%% 重连上来如果是在ready 状态，表明在重连前已经下一波了
in_ready({take_ready_when_reconnect, Rid}, Combat) ->
    ?COMBAT_INFO("take ready when reconnect in ready ~w",[Rid]),
    Combat1 = combat_util:take_ready(Rid, Combat),
    case combat_util:is_all_ready(Combat1) of
        true ->
            combat_dict:save_wave_begin_time(),
            next_round_begin(Combat1);
        false ->
            continue(in_ready, Combat1, 0)
    end;


in_ready(_Msg, Combat) ->
    ?COMBAT_INFO("other msg when in ready ~w", [_Msg]),
    continue(in_ready, Combat, 0).


%%%% .............. in_round_begin_play ..............

in_round_begin_play(_, Combat = #combat{is_pause = {_, _}}) ->
    continue(in_round_begin_play, Combat, infinity);

in_round_begin_play(timeout, Combat = #combat{combat_roles = CombatRoles, is_combat_end = {M, F, A}}) ->
    case erlang:apply(M, F, [Combat | A]) of
        {true, b_win} ->
            combat_end(Combat, b_win);
        {true, Winner} ->
            combat_end(Combat, Winner);
        {false, next_wave, NewWave, DefendInfo, Formation, TarName} ->
            save_dead_monster(Combat),
            NewCombat = next_wave_begin(Combat, NewWave, DefendInfo, Formation, TarName),
            ?COMBAT_INFO("next wave ~w",[NewCombat#combat.wave]),
            case check_need_select_buff(NewCombat) of 
                {true, NCombat, Timeout} ->
                    continue(in_select_buff, NCombat, Timeout);
                _ ->
                    continue(in_ready, combat_util:reset_is_ready(NewCombat), next_wave_timeout(Combat, CombatRoles)) 
            end;
        false ->
            next_action(Combat)
    end;

in_round_begin_play({round_begin_play_over, Rid}, Combat) ->
    ?COMBAT_INFO("round begin play over ~w",[Rid]),
    Combat1 = combat_util:play_over(Rid, Combat),
    case combat_util:is_all_play_over(Combat1) of
        true ->
            continue(in_round_begin_play, Combat1, 1);
        false ->
            continue(in_round_begin_play, Combat1, 0)
    end;

%% 断线再上的时候，会在in_play阶段收到take_ready, 这个时候客户端不会播上个播报，也不会发play_over，
%% 所有这个时候会卡几秒等待播放超时 所有在这个地方直接播放完成

in_round_begin_play({take_ready_when_reconnect, Rid}, Combat = #combat{combat_roles = Roles}) ->
    case combat_dict:last_round_begin_notify() of
        undefined ->
            %% 到这一步肯定是出错了
            ?ERR("take ready in round begin play ~w",[Rid]),
            next_round_begin(Combat);
        Notify ->
            Packet = proto_lib:pack(20002, Notify),
            notify_all(Roles, Packet),
            continue(in_round_begin_play, Combat, ?ROUND_BEGIN_PLAY_TIMEOUT)
    end;

in_round_begin_play(_Msg, Combat) ->
    ?COMBAT_INFO("other msg when in_round_begin_play ~w",[_Msg]),
    continue(in_round_begin_play, Combat, 0).

%%%%  ......... in_action ...........

in_action(_, Combat = #combat{is_pause = {_, _}}) ->
    continue(in_action, Combat, infinity);

in_action(timeout, Combat) ->
    do_action(Combat);

%% 断线上来再上线的时候，客户端加载好会发take_ready
in_action({take_ready_when_reconnect, _Rid}, Combat) ->
    ?COMBAT_INFO("take ready when reconnect in action ~w",[_Rid]),
    continue(in_action, Combat, 0);

in_action(_Msg, Combat) ->
    ?COMBAT_INFO("other msg when in_action ~w",[_Msg]),
    continue(in_action, Combat, 0).


%%%% .............. in_play ..............

in_play(_, Combat = #combat{is_pause = {_, _}}) ->
    continue(in_play, Combat, infinity);

in_play(timeout, Combat = #combat{combat_roles = CombatRoles, is_combat_end = {M, F, A}}) ->
    ?COMBAT_INFO("播报完成，继续下一回合"),
    combat_statistics:sync(Combat),
    case erlang:apply(M, F, [Combat | A]) of
        {true, Winner} ->
            Timeout = util:if_true(combat_util:need_enter_combat(Combat), 800, 1),
            continue(in_end, Combat#combat{combat_result = Winner}, Timeout);
        {false, next_wave, NewWave, DefendInfo, Formation, TarName} ->
            save_dead_monster(Combat),
            NewCombat = next_wave_begin(Combat, NewWave, DefendInfo, Formation, TarName),
            ?COMBAT_INFO("next wave ~w",[NewCombat#combat.wave]),
            case check_need_select_buff(NewCombat) of 
                {true, NCombat, Timeout} ->
                    continue(in_select_buff, NCombat, Timeout);
                _ ->
                    continue(in_ready, NewCombat, next_wave_timeout(Combat, CombatRoles)) 
            end;
        false ->
            %% 一方回合快要达到上限的时候,通知战斗快要结束了
            notify_to_end_soon(Combat),
            continue(in_ready, Combat, next_round_timeout(Combat))
    end;

in_play({play_over, Rid}, Combat = #combat{min_play_time = MinPlayTime}) ->
    ?COMBAT_INFO("play over ~w time:~w",[Rid, MinPlayTime - date:unixtime(ms)]),
    Combat1 = combat_util:play_over(Rid, Combat),
    case combat_util:is_all_play_over(Combat1) of
        true ->
            RemainTimeout = max(1, MinPlayTime - date:unixtime(ms)),
            continue(in_play, Combat1, RemainTimeout);
        false ->
            continue(in_play, Combat1, 0)
    end;

%% 断线再上的时候，会在in_play阶段收到take_ready, 这个时候客户端不会播上个播报，也不会发play_over，
%% 所有这个时候会卡几秒等待播放超时 所有在这个地方直接播放完成
in_play({take_ready_when_reconnect, Rid}, Combat) ->
    gen_fsm:send_event(self(), {play_over, Rid}),
    continue(in_play, Combat, 0);

in_play(_Msg, Combat) ->
    ?COMBAT_INFO("other msg when in_play ~w",[_Msg]),
    continue(in_play, Combat, 0).

%% 战斗延时结束处理
in_end(timeout, Combat = #combat{combat_result = Winner}) ->
    combat_end(Combat, Winner);
in_end(_Msg, Combat) ->
    continue(in_end, Combat, 0).

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Whenever a gen_fsm receives an event sent using
%% gen_fsm:send_all_state_event/2, this function is called to handle
%% the event.
%%
%% @end
%%--------------------------------------------------------------------


%% 战斗中玩家掉线
handle_event({role_disconnect, Rid}, StateName, Combat = #combat{type = CombatType}) ->
    case combat_util:is_offline(Rid, Combat) of
        true ->
            continue(StateName, Combat, 0);
        false ->
            case combat_type_data:is_pvp(CombatType) of
                ?true ->
                    do_handle_event({role_disconnect, Rid}, StateName, Combat);
                ?false ->
                    TimeRef = erlang:send_after(?minu_ms(10), self(), {role_disconnect_immediately, Rid}),
                    combat_dict:save_disconnect_timer(TimeRef),
                    continue(StateName, Combat, 0)
            end
    end;

%% 切后台
handle_event({backstage, Rid, Status, ConnPid, PlaySpeed}, StateName, Combat = #combat{type = CombatType}) ->
    case combat_type_data:is_pvp(CombatType) of
        ?true ->
            case Status of
                ?true ->
                    %% 进入后台
                    case combat_util:is_offline(Rid, Combat) of
                        true ->
                            continue(StateName, Combat, 0);
                        false ->
                            do_handle_event({role_disconnect, Rid}, StateName, Combat)
                    end;
                ?false ->
                    %% 退出后台
                    case combat_util:is_offline(Rid, Combat) of
                        false -> ok;
                        true ->
                            gen_fsm:send_all_state_event(self(), {role_login, Rid, ConnPid, PlaySpeed})
                    end,
                    continue(StateName, Combat, 0)
            end;
        ?false ->
            continue(StateName, Combat, 0)
    end;

%% 战斗中玩家重新上线
handle_event({role_login, Rid, ConnPid, PlaySpeed}, in_drama, Combat = #combat{combat_roles = CombatRoles, type = CombatType, combat_drama = CDrama}) -> % 剧情中上线
    combat_dict:clean_disconnect_timer(),
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        CombatRole = #combat_role{} ->
            NewCRole = #combat_role{pid = Pid} = CombatRole#combat_role{conn_pid = ConnPid, is_offline = false},
            NewCombatRoles = lists:keyreplace(Rid, #combat_role.id, CombatRoles, NewCRole),
            NCombat = Combat#combat{combat_roles = NewCombatRoles},
            case CDrama of
                #combat_drama{next = stop, winner = Winner} ->
                    stop_combat_end(NCombat, Winner);
                #combat_drama{next = Next, timeout = Timeout, guide_list = []} -> %% 不是引导中 跳过剧情
                    pack_send(CombatType, ConnPid, 11123, {}),
                    enter_combat_when_login(Rid, Pid, NCombat, PlaySpeed),
                    ?COMBAT_INFO("role login rid ~w,connpid ~w statename ~w is timeout ~w, ~w skip_drama",[Rid, ConnPid, in_drama, Timeout, Next]),
                    continue(Next, NCombat#combat{combat_drama = CDrama#combat_drama{play_list = []}}, Timeout);
                #combat_drama{next = _Next} ->
                    enter_combat_when_login(Rid, Pid, NCombat, PlaySpeed),
                    Timeout = combat_drama:time_left(NCombat),
                    ?COMBAT_INFO("role login rid ~w,connpid ~w statename ~w is timeout ~w, ~w",[Rid, ConnPid, in_drama, Timeout, _Next]),
                    continue(in_drama, NCombat, Timeout)
            end;
        _ ->
            Timeout = combat_drama:time_left(Combat),
            continue(in_drama, Combat, Timeout)
    end;
handle_event({role_login, Rid, ConnPid, PlaySpeed}, StateName, Combat = #combat{combat_roles = CombatRoles, is_pause = IsPause, type = CombatType}) ->
    combat_dict:clean_disconnect_timer(),
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        false ->
            continue(StateName, Combat, 0);
        CombatRole ->
            ?COMBAT_INFO("role login rid ~w,connpid ~w statename ~w is pause ~w",[Rid, ConnPid, StateName, IsPause]),
            NewCRole = #combat_role{pid = Pid} = CombatRole#combat_role{conn_pid = ConnPid, is_offline = false},
            NewCombatRoles = lists:keyreplace(Rid, #combat_role.id, CombatRoles, NewCRole),
            pack_send(CombatType, ConnPid, 11123, {}),
            enter_combat_when_login(Rid, Pid, Combat, PlaySpeed),
            %% 重连登陆上来，如果是已经暂停状态 ，暂停状态改成 true_when_reconnect
            NewPauseState = case IsPause of
                                false -> false;
                                {_, PauseT} -> {true_when_reconnect, PauseT}
                            end,
            continue(StateName, Combat#combat{combat_roles = NewCombatRoles, is_pause = NewPauseState}, ?RECONNECT_READY_TIMEOUT)
    end;

handle_event({set_no_cd, IsNoCd}, StateName, Combat) ->
    case IsNoCd of
        0 -> combat_dict:set_no_cd(false);
        _ -> combat_dict:set_no_cd(true)
    end,
    continue(StateName, Combat, 0);

%% GM完成剧情
handle_event({gm_drama_finish, Rid, DramaId}, _StateName, Combat) ->
    NewCombat = combat_drama:del_do_list(DramaId, Combat),
    in_drama({drama_finish, Rid, DramaId}, NewCombat);

handle_event({watch_combat, RoleId, RolePid, RoleConnPid, PlaySpeed}, StateName, Combat = #combat{type = CombatType, round = _Round, watching_roles = WatchingRoles, combat_roles = CombatRoles, state_end_time = EndTime}) ->
    CombatPid = self(),
    case lists:keyfind(RoleId, #combat_role.id, CombatRoles) of 
         CR = #combat_role{pid = RolePid, is_auto = IsAuto} ->
            Packet = gen_proto_when_enter_combat(Combat, util:atom_to_int(IsAuto), PlaySpeed, 2),
            Now = date:unixtime(ms),
            Timeout = case StateName of 
                in_select_buff -> max(EndTime - Now, 100);
                _ when CombatType =:= ?COMBAT_TYPE_TOWER -> max(EndTime - Now, 100);
                _ -> util:check_range(EndTime - Now, 100, 3500) 
            end,
            role_lib:cast(by_pid, RolePid, {fun(R = #role{}) -> 
                    ?COMBAT_INFO("角色[~ts] ==进入观战 com_pid:~w statename:~w type:~w round:~w timeout:~w", [R#role.name, CombatPid, StateName, CombatType, _Round, Timeout]),
                    pack_send(CombatType, RoleConnPid, 20013, Packet),
                    {ok, R#role{combat_pid = CombatPid, status = ?status_combat}}
            end}),
            continue(StateName, Combat#combat{combat_roles = lists:keyreplace(RoleId, #combat_role.id, CombatRoles, CR#combat_role{watching = ?true, conn_pid = RoleConnPid, is_offline = false}), min_play_time = Now + Timeout}, Timeout);
        _ ->
            Proto = gen_proto_when_enter_combat(Combat, ?true, PlaySpeed, 2),
            role_lib:cast(by_pid, RolePid, {fun(R = #role{misc = Misc}) -> role:pack_send(R, 20039, Proto),
                                                                           {ok, R#role{misc = Misc#role_misc{combat_watch_pid = CombatPid}}}
                                            end}),
            continue(StateName, Combat#combat{watching_roles = [{RoleId, RolePid, RoleConnPid} | lists:keydelete(RoleId, 1, WatchingRoles)]}, 0) 
    end;

handle_event({quit_watch_combat, RoleId}, StateName, Combat = #combat{watching_roles = WatchingRoles, combat_roles = CombatRoles}) ->
    case lists:keyfind(RoleId, 1, WatchingRoles) of
        false ->
            case lists:keyfind(RoleId, #combat_role.id, CombatRoles) of 
                R = #combat_role{pid = RolePid} ->
                    ?COMBAT_INFO("角色[~ts] ==退出观战 statename:~w type:~w", [R#combat_role.name, StateName, Combat#combat.type]),
                    do_quit_watch_combat(RolePid),
                    continue(StateName, Combat#combat{combat_roles = lists:keyreplace(RoleId, #combat_role.id, CombatRoles, R#combat_role{watching = ?false, is_offline = true})}, check_offline);
                _ ->
                    continue(StateName, Combat, 0) 
            end;
        {_, RolePid, _ConnPid} ->
            do_quit_watch_combat(RolePid),
            continue(StateName, Combat#combat{watching_roles = lists:keydelete(RoleId, 1, WatchingRoles)}, 0)
    end;

handle_event(_Event, StateName, Combat) ->
    continue(StateName, Combat, 0).


handle_sync_event({quit_combat, Rid}, _From, StateName, Combat = #combat{type = _CombatType, combat_roles = _CombatRoles}) ->
    case combat_util:quit_combat(Rid, Combat) of
        {false, Msg}->
            continue(StateName, {false, Msg}, Combat, 0);
        Result ->
            case combat_end(Combat#combat{replay_info = undefined}, Result, quit) of
                {stop, Reason, NewCombat} ->
                    {stop, Reason, ok, NewCombat};
                {next_state, NewStateName, NewCombat, TimeOut} ->
                    {reply, ok, NewStateName, NewCombat, TimeOut}
            end
    end;

handle_sync_event({quit_combat2, Rid}, _From, StateName, Combat = #combat{type = ?COMBAT_TYPE_DIAL_DUN_HEAVEN, on_role_combat_end = OnRoleCombatEnd, combat_roles = _CombatRoles}) ->
    case OnRoleCombatEnd of
        {_, _, [{?true, _Flag, _UnitIds, _Round, 1, _BRound, _ChapterId, _OrderId, _FormationType, _PosInfo, _StarInfo}]} ->
            case combat_util:quit_combat(Rid, Combat) of
                {false, Msg}->
                    continue(StateName, {false, Msg}, Combat, 0);
                Result ->
                    case combat_end(Combat#combat{replay_info = undefined}, Result, quit2) of
                        {stop, Reason, NewCombat} ->
                            {stop, Reason, ok, NewCombat};
                        {next_state, NewStateName, NewCombat, TimeOut} ->
                            {reply, ok, NewStateName, NewCombat, TimeOut}
                    end
            end;
        _ ->
            continue(StateName, {false, ?T("神装副本只有boss关1队才能跳过战斗")}, Combat, 0)
    end;
handle_sync_event({quit_combat2, _Rid}, _From, StateName, Combat = #combat{type = _CombatType, combat_roles = _CombatRoles}) ->
    continue(StateName, {false, ?T("参数错误")}, Combat, 0);

handle_sync_event(skip_combat_sync, _From, StateName, Combat = #combat{type = ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM, combat_roles = CombatRoles, round = Round}) ->
    case  Round < 4 of
        true ->
            continue(StateName, {false, ?T("观战三回合才可跳过")}, Combat, 0);
        _ ->
            NewCombatRoles = [R#combat_role{watching = ?false} || R <- CombatRoles],
            continue(StateName, ok, Combat#combat{is_skip = ?true, combat_roles = NewCombatRoles}, 0)
    end;

%% 暂停的时候不处理下面这些消息
handle_sync_event(_, _From, StateName, Combat = #combat{is_pause = {true, _}}) ->
    continue(StateName, ok, Combat, infinity);

handle_sync_event(_Event, _From, StateName, Combat) ->
    continue(StateName, ok, Combat, 0).

%%--------------------------------------------------------------------
%% @private
%% @doc
%% This function is called by a gen_fsm when it receives any
%% message other than a synchronous or asynchronous event
%% (or a system message).
%%
%% @end
%%--------------------------------------------------------------------
handle_info({do_fun, M, F, A}, StateName, Combat) ->
    try apply(M, F, [StateName, Combat | A]) of
        {next_state, in_ready} ->
            continue(in_ready, Combat, 1000);
        _Result ->
            ?DEBUG("~w", [_Result]),
            continue(StateName, Combat, 0)
    catch X:E ->
        ?ERR("~w,~w {m:f}:~w",[X, E, {M,F}]),
        continue(StateName, Combat, 0)
    end;

handle_info({skip_combat}, StateName, Combat = #combat{combat_roles = CombatRoles}) ->
    NewCombatRoles = [R#combat_role{watching = ?false} || R <- CombatRoles],
    continue(StateName,  Combat#combat{is_skip = ?true, combat_roles = NewCombatRoles}, 0);

handle_info(win, _StateName, Combat) ->
    combat_end(Combat, a_win);

handle_info(lose, _StateName, Combat) ->
    combat_end(Combat, b_win);

handle_info({win, Rid}, StateName, Combat = #combat{combat_roles = Roles}) ->
    case lists:keyfind(Rid, #combat_role.id, Roles) of
        false ->
            continue(StateName, Combat, 0);
        #combat_role{group = ?COMBAT_GROUP_A} ->
            combat_end(Combat, a_win);
        #combat_role{group = ?COMBAT_GROUP_B} ->
            combat_end(Combat, b_win)
    end;

handle_info({lose, Rid}, StateName, Combat = #combat{combat_roles = Roles}) ->
    case lists:keyfind(Rid, #combat_role.id, Roles) of
        false ->
            continue(StateName, Combat, 0);
        #combat_role{group = ?COMBAT_GROUP_A} ->
            combat_end(Combat, b_win);
        #combat_role{group = ?COMBAT_GROUP_B} ->
            combat_end(Combat, a_win)
    end;

handle_info(stop, _StateName, Combat) ->
    combat_end(Combat, draw);

handle_info(combat_timeout, _StateName, Combat) ->
    ?COMBAT_INFO("combat_timeout", []),
    combat_end(Combat, b_win);

handle_info({role_disconnect_immediately, Rid}, StateName, Combat) ->
    do_handle_event({role_disconnect, Rid}, StateName, Combat);

handle_info(_Info, StateName, Combat) ->
    continue(StateName, Combat, 0).

%%--------------------------------------------------------------------
%% @private
%% @doc
%% This function is called by a gen_fsm when it is about to
%% terminate. It should be the opposite of Module:init/1 and do any
%% necessary cleaning up. When it returns, the gen_fsm terminates with
%% Reason. The return value is ignored.
%%
%% @end
%%--------------------------------------------------------------------
-spec(terminate(Reason :: normal | shutdown | {shutdown, term()}
| term(), StateName :: atom(), Combat:: term()) -> term()).
terminate(_Reason, _StateName, Combat = #combat{combat_roles = Roles, watching_roles = WatchRoles, terminate_func = TerminateFunc}) ->
    sys_env:update_counter(combat_num, -1),
    case is_atom(_Reason) of 
        true -> ?COMBAT_INFO("combat terminate ~w",[_Reason]);
        _ -> 
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("战斗出现异常结束"), util:fbin(?LS("战斗异常结束:~w"), [_StateName])),
            ?SEND_ERR(get(conn_pid), "combat_error==[ ~ts ] \n~w", [util:get(last_data_error, <<>>), _Reason])
    end,
    CombatPid = self(),
    [role_apply(async, CombatR#combat_role.pid,
                {fun(R = #role{combat_type_list = CombatTypeList, combat_pid = ComPid}) ->
                         NewRole = case CombatPid of 
                             ComPid -> R#role{combat_pid = 0, status = ?status_normal, combat_type_list = lists:keydelete(CombatPid, 2, CombatTypeList)};
                             _ -> R#role{combat_type_list = lists:keydelete(CombatPid, 2, CombatTypeList)}
                         end,
                         combat_lib:push_combat_type(NewRole),
                         {ok, NewRole};
                    (_) -> ok
                 end}) || CombatR <- Roles],

    [do_quit_watch_combat(RolePid) || {_, RolePid, _ConnPid} <- WatchRoles],
    case TerminateFunc of 
        {Mod, Fun, A} -> catch apply(Mod, Fun, [Combat | A]);
        _ -> pass 
    end,
    ok.

%%--------------------------------------------------------------------
%% @private
%% @doc
%% Convert process state when code is changed
%%
%% @end
%%--------------------------------------------------------------------
code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 超时时间是 ms
%% 超时时间是0，就继续用之前的没用完的时间，如果不是0，则重新用新的超时时间计算
continue(in_play, Combat = #combat{min_play_time = MinPlayTime}, check_offline) ->
    case combat_util:is_all_offline(Combat) of 
        true -> continue(in_play, Combat#combat{state_end_time = MinPlayTime}, 0);
        _ -> continue(in_play, Combat, 0) 
    end;
continue(in_round_begin_play, Combat = #combat{min_play_time = MinPlayTime}, check_offline) ->
    case combat_util:is_all_offline(Combat) of 
        true -> continue(in_round_begin_play, Combat#combat{state_end_time = MinPlayTime}, 0);
        _ -> continue(in_round_begin_play, Combat, 0) 
    end;
continue(StateName, Combat, check_offline) ->
    continue(StateName, Combat, 0);
continue(StateName, Combat = #combat{is_skip = ?true}, _) ->
    {next_state, StateName, Combat, 1};
continue(StateName, Combat = #combat{state_end_time = EndTime}, 0) ->
    {next_state, StateName, Combat, max(0, EndTime - date:unixtime(ms))};
continue(StateName, Combat, infinity) ->
    {next_state, StateName, Combat, infinity};
continue(StateName, Combat, TimeOut) ->
    {next_state, StateName, Combat#combat{state_end_time = date:unixtime(ms) + TimeOut}, TimeOut}.

continue(StateName, Reply, Combat = #combat{is_skip = ?true}, _) ->
    {reply, Reply, StateName, Combat, 1};
continue(StateName, Reply, Combat = #combat{state_end_time = EndTime}, 0) ->
    {reply, Reply, StateName, Combat, max(0, EndTime - date:unixtime(ms))};
continue(StateName, Reply, Combat, infinity) ->
    {reply, Reply, StateName, Combat, infinity};
continue(StateName, Reply, Combat, TimeOut) ->
    {reply, Reply, StateName, Combat#combat{state_end_time = date:unixtime(ms) + TimeOut}, TimeOut}.

%% 下个回合开始
next_round_begin(Combat = #combat{round = Round, type = CombatType}) ->

    combat_dict:save_all_alive_pos([combat_util:pos(O) || O <- combat_util:alive_objects()]),
    combat_dict:init_skill_order(),
    combat_dict:init_effect_order(),
    combat_dict:init_round_var(),

    combat_util:inc_action_count(),
    combat_dict:inc_hallows_round(),
    Combat1 = Combat#combat{round = Round + 1},
    %% 加上天平模式的额外属性
    combat_util:add_balance_attr(Combat),

    UseSkillsAfter = combat_dict:use_skill_when_trigger(),
    [combat_util:use_active_skill(A, T, SId, is_triggered) || {A, T, SId, _Arg} <- UseSkillsAfter, combat_util:is_dead(A) =:= false],

    ?COMBAT_INFO("next action round ~w,",[Round + 1]),

    %% 处理战斗出手前触发的被动技能(处理冰雪女王的被动减速在第一回合要生效)
    case combat_dict:action_count() of
        1 ->
            %% 触发战斗出手顺序计算前触发的被动技能
            [combat_util:trigger_passive_skill(Actor, when_combat_begin_before_order) || Actor <- combat_dict:all()];
        _ ->
            pass
    end,

    case combat_dict:action_count() of
        1 -> pass;
        _ ->
            combat_buff:round_begin()
    end,
    combat_util:order_objects(),
    [combat_util:trigger_passive_skill(Pos, when_round_begin) || #fight_object{pos = Pos} <- combat_util:sys_objects()],
    [begin 
         combat_util:trigger_passive_skill(ActorObject, when_round_begin)
     end || ActorObject <- combat_util:alive_objects()],
    %% 处理战斗开始时触发的被动技能
    trigger_when_combat_begin(),
    trigger_when_wave_begin(),
    combat_util:order_objects(),

    %% 20002协议的cd时间取技能计算前的
    combat_dict:save_sprite_cd_info(combat_util:calc_sprite_cd()),

    {MinTime, TimeOut} = round_begin_notify(Combat1),
    ?COMBAT_INFO("round_begin_time==~w", [TimeOut]),

    %% 神装副本实时星数用的是回合初的数据
    combat_dict:save_star_info(dungeon_heaven:calc_star_info(Combat1)),

    case combat_drama:handle(Combat1, in_round_begin_play) of
        {ok, NewCombat} ->
            Timeout = combat_drama:time_left(NewCombat),
            continue(in_drama, NewCombat, Timeout);
        _ ->
            continue(in_round_begin_play, combat_util:reset_play(Combat1#combat{min_play_time = date:unixtime(ms) + MinTime}), TimeOut) 
    end.

%% 下个出手
next_action(Combat = #combat{}) ->
    TimeOut = 1,
    ?COMBAT_INFO("next_action Timeout:~w", [TimeOut]),
    continue(in_action, combat_util:reset_play(Combat#combat{take_action = {}}), TimeOut).

%% 出手处理
do_action(Combat) ->
    do_action_sprite(),
    [combat_util:trigger_passive_skill(Pos, when_after_sprite) || #fight_object{pos = Pos} <- combat_util:alive_objects()],
    FL = auto_select_skill(combat_util:get_order_list(), 1, false, []),
    ?COMBAT_INFO("====~w", [FL]),
    [begin 
         case combat_util:is_dead(ActorPos) =:= false andalso combat_target:all_alive_enemy(ActorPos) =/= [] of 
             true ->
                 case CheckState == combat_util:check_select_new_skill(combat_dict:object(ActorPos)) of
                     true ->
                         SkillId = combat_buff:change_look_skill(combat_dict:object(ActorPos), SkillId0),
                         case combat_target:select_skill_target(ActorPos, SkillId) of
                             0 -> pass;
                             TargetPos ->
                                 case combat_util:check_skill_target(ActorPos, TargetPos, SkillId) of
                                     {true, NewTargetPos, NewSkillId} ->
                                         combat_dict:inc_skill_order(),
                                         combat_util:use_active_skill(ActorPos, NewTargetPos, NewSkillId);
                                     _ ->
                                         combat_util:trigger_passive_skill(ActorPos, when_can_not_action),
                                         combat_util:skill_cd_changed_notify(ActorPos)
                                 end
                         end;
                     _ ->
                         case combat_util:auto_select_skill(ActorPos, 0) of
                             {true, _, SkillId0_1} ->
                                 SkillId = combat_buff:change_look_skill(combat_dict:object(ActorPos), SkillId0_1),
                                 case combat_target:select_skill_target(ActorPos, SkillId) of
                                     0 -> pass;
                                     TargetPos ->
                                         case combat_util:check_skill_target(ActorPos, TargetPos, SkillId) of
                                             {true, NewTargetPos, NewSkillId} ->
                                                 combat_dict:inc_skill_order(),
                                                 combat_util:use_active_skill(ActorPos, NewTargetPos, NewSkillId);
                                             _ ->
                                                 combat_util:trigger_passive_skill(ActorPos, when_can_not_action),
                                                 combat_util:skill_cd_changed_notify(ActorPos)
                                         end
                                 end;
                             _ ->
                                 pass
                         end
                 end;
%%                 case combat_util:auto_select_skill(ActorPos, 0) of
%%                     {true, _, SkillId0_1} ->
%%                         SkillId = combat_buff:change_look_skill(combat_dict:object(ActorPos), SkillId0_1),
%%                         case combat_target:select_skill_target(ActorPos, SkillId) of
%%                             0 -> pass;
%%                             TargetPos ->
%%                                 case combat_util:check_skill_target(ActorPos, TargetPos, SkillId) of
%%                                     {true, NewTargetPos, NewSkillId} ->
%%                                         combat_dict:inc_skill_order(),
%%                                         combat_util:use_active_skill(ActorPos, NewTargetPos, NewSkillId);
%%                                     _ ->
%%                                         combat_util:skill_cd_changed_notify(ActorPos)
%%                                 end
%%                         end;
%%                     _ ->
%%                         pass
%%                 end;
             _ -> pass 
         end
     end || {_Idx, _Priority, ActorPos, _TargetPos, SkillId0, CheckState} <- FL],
    %% [combat_util:trigger_passive_skill(Enemy, when_enemy_round_end) || Enemy <- combat_target:all_alive_enemy(Actor)],
    [combat_util:trigger_passive_skill(Pos, when_round_end) || #fight_object{pos = Pos} <- combat_util:sys_objects()],
    [combat_util:trigger_passive_skill(Pos, when_round_end) || #fight_object{pos = Pos} <- combat_util:alive_objects()],
    {Timeout, MinPlayTime} = skill_plays_notify(Combat),
    continue(in_play, Combat#combat{min_play_time = date:unixtime(ms) + MinPlayTime}, Timeout).

do_action_sprite() ->
    APower = combat_dict:get_power(?COMBAT_GROUP_A),
    BPower = combat_dict:get_power(?COMBAT_GROUP_B),
    SpriteOrders =
        case {combat_dict:object(?A_GROUP_SPRITE_POS), combat_dict:object(?B_GROUP_SPRITE_POS)} of
            {#fight_object{fight_attr = #attr{speed = ASSpeed}}, #fight_object{fight_attr = #attr{speed = BSSpeed}}} when {ASSpeed, APower} >= {BSSpeed, BPower} ->
                [?A_GROUP_SPRITE_POS, ?B_GROUP_SPRITE_POS];
            {#fight_object{}, #fight_object{}} ->
                [?B_GROUP_SPRITE_POS, ?A_GROUP_SPRITE_POS];
            {#fight_object{}, _} ->
                [?A_GROUP_SPRITE_POS];
            {_, #fight_object{}} ->
                [?B_GROUP_SPRITE_POS];
            _ -> []
        end,
    SpriteFL = auto_select_skill(SpriteOrders, 1, false, []),
    ?COMBAT_INFO("====~w", [SpriteFL]),
    [begin
         case combat_util:is_dead(ActorPos) =:= false andalso combat_target:all_alive_enemy(ActorPos) =/= [] of
             true ->
                 SkillId = combat_buff:change_look_skill(combat_dict:object(ActorPos), SkillId0),
                 case combat_target:select_skill_target(ActorPos, SkillId) of
                     0 -> pass;
                     TargetPos ->
                         case combat_util:check_skill_target(ActorPos, TargetPos, SkillId) of
                             {true, NewTargetPos, NewSkillId} ->
                                 combat_dict:inc_skill_order(),
                                 combat_util:use_active_skill(ActorPos, NewTargetPos, NewSkillId);
                             _ ->
                                 combat_util:skill_cd_changed_notify(ActorPos)
                         end
                 end;
             _ -> pass
         end
     end || {_Idx, _Priority, ActorPos, _TargetPos, SkillId0, _CheckState} <- SpriteFL],
    combat_util:order_objects().

%% 自动选择技能
auto_select_skill([], _Idx, true, L) ->
    util:keys_sort([{asc,1}, 2], L);
auto_select_skill([], _Idx, _Flag, L) ->
    lists:reverse(L);
auto_select_skill([ActorPos | T], Idx, Flag, L) ->
    %% case combat_util:is_dead(ActorPos) =:= false of 
    case combat_util:auto_select_skill(ActorPos, 0) of
        {true, TargetPos, SkillId} ->
            #skill_data{priority = Priority} = skill_data:get_skill(SkillId),
            NewFlag = Flag orelse Priority > 0,
            CheckState = combat_util:check_select_new_skill(combat_dict:object(ActorPos)),
            auto_select_skill(T, Idx + 1, NewFlag, [{Idx, Priority, ActorPos, TargetPos, SkillId, CheckState} | L]);
        _ ->
            auto_select_skill(T, Idx, Flag, L)
    end.


notify_to_end_soon(#combat{type = CombatType, combat_roles = CombatRoles}) ->
    case need_notice_end_soon() of
        true ->
            combat_dict:incr_notice_end_soon_count(),
            Msg = util:format_ex(?T("战斗持续时间过长，请尽快分出胜负"),[]),
            [pack_send(CombatType, ConnPid, 12741, {Msg}) || #combat_role{conn_pid = ConnPid, watching = ?true} <- CombatRoles];
        false ->
            pass
    end.

need_notice_end_soon() -> false.


trigger_when_combat_begin() ->
    case combat_dict:action_count() of
        1 ->
            %% 触发战斗开始时的被动技能
            [combat_util:trigger_passive_skill(Actor, when_combat_begin) || Actor <- combat_dict:all()];
        _ ->
            pass
    end.


trigger_when_wave_begin() ->
    case combat_dict:wave_action_count() =:= 1 of 
        true ->
            combat_dict:save_wave_begin_time(),
            [combat_util:trigger_passive_skill(Actor, when_wave_begin) || Actor <- combat_dict:all()];
        false -> pass
    end.

%% ready timeout 超时表明肯定有人掉线了
set_offline_when_ready_timeout(Combat = #combat{combat_roles = CombatRoles}) ->
    Map = fun(CR = #combat_role{is_ready = false, is_offline = false}) ->
                  ?COMBAT_INFO("角色[~ts]好像掉线了", [CR#combat_role.name]),
                  CR;
                        %% CR#combat_role{is_offline = true};
             (Other) -> Other
        end,
    New = [Map(R) || R <- CombatRoles],
    Combat#combat{combat_roles = New}.

next_wave_timeout(Combat, CombatRoles) ->
    case [CR || CR = #combat_role{is_offline = false} <- CombatRoles] of
        [] -> 1;
        _ -> ready_timeout(Combat)
    end.


next_wave_begin(Combat = #combat{type = Type, combat_roles = CombatRoles, formation = Formation, multi_wave_defend = TotalDefend, total_wave = TotalWave0,
    watching_roles = WatchRoles}, NewWave, DefendList, BFormation, TargetRoleName) ->
    combat_dict:set_wave_count(NewWave),
    {BFormationType, BFormationLev} = util:if_undefined(BFormation, combat_dict:get_formation(?COMBAT_GROUP_B)),
    combat_dict:set_formation(?COMBAT_GROUP_B, {BFormationType, BFormationLev}),
    NewFormation = lists:keystore(?COMBAT_GROUP_B, 1, Formation, {?COMBAT_GROUP_B, BFormationType, BFormationLev}),
    combat_util:prepare_next_wave(Combat, DefendList),
    NewCombat = Combat#combat{wave = NewWave, defend_list = DefendList, formation = NewFormation, target_role_name = TargetRoleName},
    Objects = combat_util:a_fight_object_p() ++ combat_util:b_fight_object_p(),
    TotalWave = total_wave(TotalWave0, TotalDefend),
    ?COMBAT_INFO("20020 ~w,~w",[Type, Objects]),

    %% 保存下一波播报，如果协议有改动，这个地方也需要改
    HaloList = [{?COMBAT_GROUP_A, combat_dict:get_group_halo(?COMBAT_GROUP_A)}, {?COMBAT_GROUP_B, combat_dict:get_group_halo(?COMBAT_GROUP_B)}],
    {ActorName, TargetName} = get_combat_role_name(CombatRoles, TargetRoleName),
    Notify = {Type, NewFormation, Objects, ?true, combat_util:object_buffs(), NewWave, TotalWave, TargetName, ActorName, HaloList},
    combat_dict:save_replay({20020, Notify}),

    [pack_send(Type, ConnPid, 20020, {Type, NewFormation, Objects, util:atom_to_int(IsAuto), combat_util:object_buffs(), NewWave, TotalWave, TargetName, ActorName, HaloList})||#combat_role{is_auto = IsAuto, conn_pid = ConnPid, watching = ?true} <- CombatRoles],

    [pack_send(Type, ConnPid, 20020, {Type, NewFormation, Objects, ?true, combat_util:object_buffs(), 
        NewWave, TotalWave, TargetName, ActorName, HaloList})|| {_, _, ConnPid} <- WatchRoles],
    NewCombat.



%% Winner :: a_win | b_win | draw
combat_end(Combat, Winner) ->
    combat_end(Combat, Winner, normal).

combat_end(Combat, Winner, EndType) ->
    case combat_drama:combat_end(Combat, Winner) of
        {ok, NewCombat} ->
            Timeout = combat_drama:time_left(NewCombat),
            continue(in_drama, NewCombat, Timeout);
        _ ->
            save_dead_monster(Combat),
            stop_combat_end(Combat, Winner, EndType)
    end.

stop_combat_end(Combat, Winner) ->
    stop_combat_end(Combat, Winner, normal).
stop_combat_end(Combat = #combat{on_combat_end = OnCombatEnd}, Winner, EndType) ->
    ?COMBAT_INFO("on combat end ~w",[OnCombatEnd]),
    on_combat_end(OnCombatEnd),
    ReplayInfo = combat_end:save_combat_replay(Combat, Winner),
    combat_end:combat_end_notify(Combat, Winner, ReplayInfo, EndType),
    unit:combat_end(Combat, Winner),
    {stop, normal, Combat}.

notify_all(CombatRoles, Packet) ->
    case combat_util:need_enter_combat(combat_dict:combat_type()) of
        false -> skip;
        _ ->
            ?COMBAT_INFO("notify_all:~w", [CombatRoles]),
            [role:send(ConnPid, Packet) || #combat_role{conn_pid = ConnPid, is_offline = false, watching = ?true} <- CombatRoles] 
    end.

round_begin_notify(Combat = #combat{combat_roles = Roles, round_countdown = CountDown, watching_roles = WatchRoles, type = CombatType}) ->
    SkillPlays = combat_util:pop_skill_plays(),
    ActionRound = show_action_round(),
    HallowsList = [{?COMBAT_GROUP_A, combat_dict:get_hallows_round(?COMBAT_GROUP_A)}, {?COMBAT_GROUP_B, combat_dict:get_hallows_round(?COMBAT_GROUP_B)}],
    SpriteCdInfo = combat_dict:get_sprite_cd_info(),
    Notify = {0,
              0,
              <<>>,
        combat_dict:pop_all_alive_pos(),
        SkillPlays,
        combat_dict:pop_all_buff_play(),
        CountDown,                %%  回合倒计时
        ActionRound,
        CombatType,
        HallowsList,
        SpriteCdInfo
    },
    ?COMBAT_INFO("combatpid ~w round ~w begin notify ~w skill_plays=~w=~w",[self(), ActionRound, Notify, length(SkillPlays), SkillPlays]),

    combat_dict:save_last_round_begin_notify(Notify),

    Packet = proto_lib:pack(20002, Notify),
    combat_dict:save_replay(Packet),
    notify_all(Roles, Packet),
    [role:send(ConnPid, Packet) || {_, _, ConnPid} <- WatchRoles],
    case combat_util:need_enter_combat(Combat) of
        true -> 
            PlayTime = calc_play_time(SkillPlays),
            case combat_util:is_all_offline(Combat) of
                true -> {PlayTime, PlayTime};
                _ -> {PlayTime, PlayTime + ?ROUND_BEGIN_PLAY_TIMEOUT} 
            end;
        _ -> {1, 1}
    end.

%% 通知战斗播报 如果没有战斗播报，直接下回合
%% 返回播放的超时时间

skill_plays() ->
    SkillPlays = combat_util:pop_skill_plays(),
    BuffPlays = combat_dict:pop_all_buff_play(),
    {SkillPlays, BuffPlays}.

calc_play_time(SkillPlays) ->
    case [SkillId||#skill_play{skill_bid = SkillId} <- SkillPlays, SkillId =/= 0] of
        [] -> ?DEFAULT_MIN_PLAY_TIME;
        AllSkillId ->
            max(?DEFAULT_MIN_PLAY_TIME, lists:sum([skill_lib:min_play_time(Id) || Id <- AllSkillId]))
    end.


%% @doc 返回播放超时时间和最短播放时间

skill_plays_notify(Combat = #combat{combat_roles = Roles, watching_roles = WatchRoles, type = CombatType}) ->
    case skill_plays() of
        {[], []} -> 
            case combat_util:need_enter_combat(Combat) of 
                true -> {200, 200};
                _ -> {1, 0}
            end;
        {SkillPlays, BuffPlays} ->
            %% 出手次数
            %% 神装副本的实时星星数
            StarList = case CombatType of
                ?COMBAT_TYPE_DIAL_DUN_HEAVEN ->
                    combat_dict:get_star_info();
                _ -> []
            end,
            ActionCount = show_action_round(),
            SpriteCd = combat_util:calc_sprite_cd(),
            Packet = proto_lib:pack(20004, {SkillPlays, BuffPlays, ActionCount, CombatType, StarList, SpriteCd}),
            Packet1 = Packet,

%%            {Packet1, SkillPlays1} = makesure_packet({SkillPlays, BuffPlays, ActionCount, CombatType, StarList, SpriteCd}, Packet),
            combat_dict:save_replay(Packet1),
            notify_all(Roles, Packet1),
            [role:send(ConnPid, Packet1) || {_, _, ConnPid} <- WatchRoles],
            MinPlayTime = case combat_util:need_enter_combat(Combat) of
                              true -> max(200, calc_play_time(SkillPlays));
                              _ -> 1
                          end,
            PlayTimeout = case combat_util:is_all_offline(Combat) of
                              true -> MinPlayTime;
                              false -> MinPlayTime + ?sec_ms(35)
                          end,
%%            ?COMBAT_INFO("round:~w skill play time:~w min_time:~w ~w ~w, ~w ~w",[ActionCount, PlayTimeout, MinPlayTime, length(SkillPlays), SkillPlays, BuffPlays, StarList]),
            {PlayTimeout, MinPlayTime}
    end.

all_enter(Combat = #combat{is_robot = 1}) -> {ok, Combat};
all_enter(Combat = #combat{combat_roles = Roles}) ->
    case unit:combat_start(Combat) of
        {false, Reason} -> {false, Reason};
        ok ->
            case combat_util:need_enter_combat(Combat) of 
                false -> {ok, Combat};
                _ ->
                    CombatPid = self(),
                    do_combat_begin_role(Combat, Roles, CombatPid, []) 
            end
    end.

do_combat_begin_role(Combat, [],  _CombatPid, _SucL) ->
    {ok, Combat};
do_combat_begin_role(Combat, [#combat_role{pid = robot} | T], CombatPid, SucL) ->
    do_combat_begin_role(Combat, T, CombatPid, SucL);
do_combat_begin_role(Combat = #combat{combat_roles = Roles}, [R | T], CombatPid, SucL) ->
    ?COMBAT_INFO("角色[~ts]进入战斗", [R#combat_role.name]),
    case role:apply(sync, R#combat_role.pid,
        {fun enter_combat/2, [{CombatPid, Combat#combat.type, R#combat_role.auto_watch_model}]}
    ) of
        ok -> do_combat_begin_role(Combat, T, CombatPid, [R | SucL]);
        {ok, ConnPid}  -> 
            NewRoles = lists:keyreplace(R#combat_role.id, #combat_role.id, Roles, R#combat_role{conn_pid = ConnPid, is_offline = false, watching = ?true}),
            do_combat_begin_role(Combat#combat{combat_roles = NewRoles}, T, CombatPid, [R | SucL]);
        {false, Reason} ->
            unit:combat_end(Combat, cancel),
            [role:apply(async, R1#combat_role.pid, {fun do_combat_enter_fail/2, [self()]}) || R1 <- SucL],
            {false, Reason}
    end.

%% 战斗进入失败
do_combat_enter_fail(Role = #role{combat_type_list = CombatTypeList}, CombatPid) ->
    {ok, Role#role{combat_type_list = lists:keydelete(CombatPid, 2, CombatTypeList)}}.

%% 这个地方初始话玩家的combat_pid
enter_combat(Role = #role{combat_type_list = CombatTypeList, ui_combat_type = UICombatType}, {CombatPid, CombatType, ?COMBAT_AUTO_WATCH_MODEL_IN_UI})
    when UICombatType =/= CombatType andalso not (UICombatType =:= ?COMBAT_TYPE_ARENA_ELITE andalso CombatType =:= ?COMBAT_TYPE_ARENA_ELITE_KING) ->
    NewRole = Role#role{combat_type_list = lists:keystore(CombatType, 1, CombatTypeList, {CombatType, CombatPid})},
    combat_lib:push_combat_type(NewRole),
    {ok, ok, NewRole};
enter_combat(Role = #role{combat_type_list = CombatTypeList, combat_replay_pid = Pid}, {CombatPid, CombatType, _})
    when is_pid(Pid) andalso (CombatType == ?COMBAT_TYPE_ARENA_ELITE orelse CombatType == ?COMBAT_TYPE_ARENA_ELITE_KING) ->
    NewRole = Role#role{combat_type_list = lists:keystore(CombatType, 1, CombatTypeList, {CombatType, CombatPid})},
    combat_lib:push_combat_type(NewRole),
    {ok, ok, NewRole};
enter_combat(Role = #role{combat_type_list = CombatTypeList, ui_combat_type = UICombatType}, {CombatPid, CombatType, ?COMBAT_AUTO_WATCH_MODEL_IN_UI}) when UICombatType =/= CombatType andalso not (CombatType == ?COMBAT_TYPE_ARENA_ELITE orelse CombatType == ?COMBAT_TYPE_ARENA_ELITE_KING) ->
    NewRole = Role#role{combat_type_list = lists:keystore(CombatType, 1, CombatTypeList, {CombatType, CombatPid})},
    combat_lib:push_combat_type(NewRole),
    {ok, ok, NewRole};
enter_combat(Role = #role{combat_type_list = CombatTypeList, name = Name, misc = Misc}, {CombatPid, CombatType, Model}) ->
    OldPid = case combat_lib:combat_pid(Role, CombatType) of
        {_, OldPid1} -> OldPid1;
        _ -> 0
    end,
    case util:is_process_alive(OldPid) of
        true ->
            {ok, {false, util:fbin(?T("角色[~ts]已在战斗中"), [Name])}};
        false when Model =:= ?COMBAT_AUTO_WATCH_MODEL_IN_UI ->
            quit_watch_combat(Role),
            NewRole = Role#role{combat_pid = CombatPid, combat_type_list = lists:keystore(CombatType, 1, CombatTypeList, {CombatType, CombatPid}), misc = Misc#role_misc{combat_watch_pid = 0}},
            combat_lib:push_combat_type(NewRole),
            {ok, {ok, get('@conn_pid')}, NewRole};
        false ->
            quit_watch_combat(Role),
            NewRole = Role#role{combat_pid = CombatPid, combat_type_list = lists:keystore(CombatType, 1, CombatTypeList, {CombatType, CombatPid}), misc = Misc#role_misc{combat_watch_pid = 0}},
            combat_lib:push_combat_type(NewRole),
            {ok, ok, NewRole}
    end.

%% 断线重连
enter_combat_when_login(Rid, Pid, Combat = #combat{type = CombatType, combat_roles = CombatRoles}, PlaySpeed) ->
    case lists:keyfind(Rid, #combat_role.id, CombatRoles) of
        false -> ok;
        #combat_role{is_auto = IsAuto} ->
            Packet = gen_proto_when_enter_combat(Combat, util:atom_to_int(IsAuto), PlaySpeed, 1),
            role:apply(async, Pid, {fun(#role{link = #link{conn_pid = ConnPid}}) ->
                pack_send(CombatType, ConnPid, 20013, Packet),
                ok
            end})
    end.


%% 断线重连
gen_proto_when_enter_combat(#combat{is_pause = IsPause, type = Type, formation = Formation, wave = CurrentWave, multi_wave_defend = TotalDefend, combat_map = CombatMap, ext_args = ExtArgs
    , total_wave = TotalWave0, combat_roles = Roles, target_role_name = TargetRoleName, begin_time = BeginTime}, IsAuto, Speed, Flag) ->
    ActionCount = show_action_round(),
    Objects = combat_util:a_fight_object_p() ++ combat_util:b_fight_object_p(),
    TotalWave = total_wave(TotalWave0, TotalDefend),
    ObjectBuffs = combat_util:object_buffs(),
    DunExtArgs = list_util:keyfind(cli_ext_args, ExtArgs, []),
    StringExtArgs = list_util:keyfind(cli_string_ext_args, ExtArgs, []),

    ?COMBAT_INFO("enter combat when login ~w, dunExtArgs ~w buffs=~w",[combat_util:b_fight_object_p(), DunExtArgs, ObjectBuffs]),
    ANum = length(combat_dict:all_a()),
    {ActorName, TargetName} = get_combat_role_name(Roles, TargetRoleName),
    Suppress = combat_dict:get_suppress(),
    HaloList = [{?COMBAT_GROUP_A, combat_dict:get_group_halo(?COMBAT_GROUP_A)}, {?COMBAT_GROUP_B, combat_dict:get_group_halo(?COMBAT_GROUP_B)}],
    HallowsList = [{?COMBAT_GROUP_A, combat_dict:get_hallows_round(?COMBAT_GROUP_A), ?HALLOWS_ACTION_ROUND}, {?COMBAT_GROUP_B, combat_dict:get_hallows_round(?COMBAT_GROUP_B), ?HALLOWS_ACTION_ROUND}],
    {Type, Formation, Objects, IsAuto, ObjectBuffs, CurrentWave, TotalWave, Speed, CombatMap, DunExtArgs,
        ActionCount, ANum, TargetName, ActorName, BeginTime, Suppress, Flag, HaloList, HallowsList, StringExtArgs}.

play_speed(CombatType, Speed) ->
    case combat_type_data:is_pvp(CombatType) of
        %% ?true -> 2;
        _ -> Speed
    end.

combat_begin_notify(#combat{type = Type, combat_roles = Roles, combat_map = CombatMap}) ->
    ?COMBAT_INFO("combat begin ~w, combat pid ~w ~n",[[R#combat_role.id || R <- Roles], self()]),
    combat_dict:save_replay({20000, {Type, CombatMap}}),
    [pack_send(Type, ConnPid, 20000, {Type, CombatMap}) || #combat_role{conn_pid = ConnPid, watching = ?true} <- Roles].

%% @doc 地图加载完成，如果没有剧情，则直接通知 加载战斗单位
notify_load_fight_object(#combat{type = CombatType, combat_roles = Roles, wave = CurrentWave, formation = Formation, multi_wave_defend = TotalDefend, ext_args = ExtArgs, target_role_name = TargetRoleName,
    total_wave = TotalWave0}) ->
    Objects = combat_util:a_fight_object_p() ++ combat_util:b_fight_object_p(),
    TotalWave = total_wave(TotalWave0, TotalDefend),
    DunExtArgs = list_util:keyfind(cli_ext_args, ExtArgs, []),
    StringExtArgs = list_util:keyfind(cli_string_ext_args, ExtArgs, []),
    %% 在combat进程保存战斗播报
    ANum = length(combat_dict:all_a()),
    {ActorName, TargetName} = get_combat_role_name(Roles, TargetRoleName),
    Suppress = combat_dict:get_suppress(),
    HaloList = [{?COMBAT_GROUP_A, combat_dict:get_group_halo(?COMBAT_GROUP_A)}, {?COMBAT_GROUP_B, combat_dict:get_group_halo(?COMBAT_GROUP_B)}],
    HallowsList = [{?COMBAT_GROUP_A, combat_dict:get_hallows_round(?COMBAT_GROUP_A), ?HALLOWS_ACTION_ROUND}, {?COMBAT_GROUP_B, combat_dict:get_hallows_round(?COMBAT_GROUP_B), ?HALLOWS_ACTION_ROUND}],
    Notify = {CombatType, Formation, Objects, ?true, CurrentWave, TotalWave, 2, DunExtArgs, TargetName, ANum, ActorName, Suppress, HaloList, HallowsList, StringExtArgs},
    combat_dict:save_replay({20027, Notify}),
    Send = fun(Role, IsAuto) ->
        pack_send(CombatType, Role, 20027, {CombatType, Formation, Objects, util:atom_to_int(IsAuto), CurrentWave, TotalWave, play_speed(CombatType, Role#role.play_speed), DunExtArgs, TargetName, ANum, ActorName, Suppress, HaloList, HallowsList, StringExtArgs}),
        ok
    end,
    [role_apply(async, R#combat_role.pid, {Send, [R#combat_role.is_auto]}) || R = #combat_role{watching = ?true} <- Roles].

get_combat_role_name([#combat_role{name = ActorName}], TargetRoleName) ->
    {ActorName, TargetRoleName};
get_combat_role_name([#combat_role{name = ActorName}, #combat_role{name = TargetName}], _) ->
    {ActorName, TargetName}.

total_wave(undefined, MulDefs) ->
    length(MulDefs);
total_wave(0, MulDefs) ->
    length(MulDefs);
total_wave(TotalWave, _) ->
    TotalWave.

end_time(CombatType) ->
    case combat_type_data:max_time(CombatType) of
        0 -> 0;
        Seconds -> date:unixtime() + Seconds + 2    %% 服务端的时间 比 客户端 多点
    end.

save_dead_monster(#combat{ext_args = ExtArgs, defend_list = DefendList}) ->
    case lists:keyfind(unit, 1, ExtArgs) of
        false -> pass;
        _ ->
            do_save_dead_monster(DefendList)
    end.

do_save_dead_monster([]) -> pass;
do_save_dead_monster([#fight_object{object_type = ?FIGHT_TYPE_MON, object_bid = Bid, pos = Pos} | T]) ->
    FightPos = Pos + ?MAX_PARTICIPANT_NUM,
    case combat_util:is_dead(FightPos) of
        true -> combat_dict:save_dead_monster(Bid);
        false -> pass
    end,
    do_save_dead_monster(T).


on_combat_begin({M, F, A}) ->
    catch apply(M, F, A ++ [self()]);
on_combat_begin(Fun) when is_function(Fun) ->
    catch Fun(self());
on_combat_begin(_) -> ok.

on_combat_end({M, F, A}) ->
    catch apply(M, F, A ++ [self()]);
on_combat_end(Fun) when is_function(Fun) ->
    catch Fun(self());
on_combat_end(_) -> ok.


do_handle_event({role_disconnect, Rid}, in_load_map, Combat) ->
    ?COMBAT_INFO("role disconnect ~w,in load map", [Rid]),
    Combat1 = combat_util:change_offline_state(Rid, true, Combat),
    gen_fsm:send_event(self(), {load_map_finish, Rid}),
    continue(in_load_map, Combat1#combat{is_pause = false}, 0);
do_handle_event({role_disconnect, Rid}, in_ready, Combat) ->
    ?COMBAT_INFO("role disconnect ~w,in ready", [Rid]),
    Combat1 = combat_util:change_offline_state(Rid, true, Combat),
    gen_fsm:send_event(self(), {take_ready, Rid}),
    continue(in_ready, Combat1#combat{is_pause = false}, 0);
do_handle_event({role_disconnect, Rid}, in_action, Combat) ->
    ?COMBAT_INFO("role disconnect ~w,in action", [Rid]),
    Combat1 = combat_util:change_offline_state(Rid, true, Combat),
    continue(in_action, Combat1#combat{is_pause = false}, 0);
do_handle_event({role_disconnect, Rid}, in_play, Combat) ->
    ?COMBAT_INFO("role disconnect ~w,when in play", [Rid]),
    Combat1 = combat_util:change_offline_state(Rid, true, Combat),
    gen_fsm:send_event(self(), {play_over, Rid}),
    continue(in_play, Combat1#combat{is_pause = false}, 0);
do_handle_event({role_disconnect, Rid}, StateName, Combat) ->
    ?COMBAT_INFO("role disconnect ~w,when in ~w", [Rid, StateName]),
    Combat1 = combat_util:change_offline_state(Rid, true, Combat),
    continue(StateName, Combat1#combat{is_pause = false}, 1);
do_handle_event(_Info, StateName, Combat) ->
    continue(StateName, Combat, 0).

do_quit_watch_combat(RolePid) ->
    Pid = self(),
    role_lib:cast(by_pid, RolePid, {fun(R = #role{misc = Misc = #role_misc{combat_watch_pid = Pid1}}) when Pid =:= Pid1 ->
        %% role:pack_send(R, 20040, {}),
        {ok, R#role{misc = Misc#role_misc{combat_watch_pid = 0}}};
      (R = #role{combat_pid = Pid1}) when Pid =:= Pid1 ->
        %% role:pack_send(R, 20040, {}),
        {ok, R#role{combat_pid = 0, status = ?status_normal}};
      (_) -> ok
    end}).

load_map_timeout(Combat) ->
    case combat_util:need_enter_combat(Combat) of
        true -> ?LOAD_MAP_TIMEOUT;
        false -> 1
    end.

ready_timeout(Combat) ->
    case combat_util:need_enter_combat(Combat) andalso not combat_util:is_all_offline(Combat) of
        true -> ?READY_TIMEOUT;
        false -> 1
    end.

next_round_timeout(Combat) ->
    case combat_util:need_enter_combat(Combat) andalso not combat_util:is_all_offline(Combat) of
        true -> ?NEXT_ROUND_TIME;
        false -> 1
    end.

pack_send(CombatType, _Role = #role{link = #link{conn_pid = ConnPid}}, Cmd, Data) ->
    pack_send(CombatType, ConnPid, Cmd, Data);
pack_send(CombatType, ConnPid, Cmd, Data) ->
    case combat_util:need_enter_combat(CombatType) of
        true when is_pid(ConnPid) ->
            role:pack_send(ConnPid, Cmd, Data);
        _ ->
            ok
    end.

%% 角色调用
role_apply(_Type, robot, _Mfa) ->
    skip;
role_apply(Type, #combat_role{pid = Pid}, Mfa) ->
    role_apply(Type, Pid, Mfa);
role_apply(Type, Pid, Mfa) ->
    case combat_util:need_enter_combat(combat_dict:combat_type()) of
        false -> skip;
        _ -> role:apply(Type, Pid, Mfa)
    end.

%% 显示回合
show_action_round() ->
    case combat_dict:combat_type() of 
        ?COMBAT_TYPE_ENDLESS -> combat_dict:wave_action_count();
        _ -> combat_dict:action_count()
    end.

%% 判断是否需要选择buff
check_need_select_buff(Combat = #combat{select_buff_callback = {M, F, A}}) ->
    apply(M, F, [Combat | A]);
check_need_select_buff(_Combat) ->
    false.

makesure_packet(T, Packet) ->
    ?MODULE:makesure_packet(T, Packet, 1).

makesure_packet({SkillPlays, BuffPlays, ActionCount, CombatType, StarList, SpriteCd}, _Packet, 10) ->
    Packet1 = proto_lib:pack(20004, {SkillPlays, BuffPlays, ActionCount, CombatType, StarList, SpriteCd}),
    {Packet1, SkillPlays};
makesure_packet({SkillPlays, BuffPlays, ActionCount, CombatType, StarList, SpriteCd}, Packet, N) ->
    OriginSize = byte_size(Packet),
    case OriginSize >= 35000 of
        true ->
            Len = length(SkillPlays),
            SkillPlays1 = lists:sublist(SkillPlays, util:floor(Len * 0.85)),
            Packet1 = proto_lib:pack(20004, {SkillPlays1, BuffPlays, ActionCount, CombatType, StarList, SpriteCd}),
            NewSize = byte_size(Packet1),
            ?INFO("OriginSize:~w NewSize:~w ~w", [OriginSize, NewSize, N]),
            T1 = {SkillPlays1, BuffPlays, ActionCount, CombatType, StarList, SpriteCd},
            ?MODULE:makesure_packet(T1, Packet1, N + 1);
        false ->
            {Packet, SkillPlays}
    end.