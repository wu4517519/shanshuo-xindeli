%%----------------------------------------------------
%% 战斗系统远程调用
%%----------------------------------------------------
-module(combat_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("combat.hrl").
-include("link.hrl").
-include("formation.hrl").
-include("role_misc.hrl").
-include("vip.hrl").
-include("trigger.hrl").

%% 准备
handle(20001, _, Role = #role{id = Rid, combat_pid = CombatPid}) when is_pid(CombatPid) ->
    combat:take_ready(CombatPid, Rid),
    {reply, {?true, <<>>}, Role};

handle(20001, _, Role = #role{id = Rid, combat_replay_pid = ReplayPid}) when is_pid(ReplayPid) ->
    combat_replay_server:take_ready(ReplayPid, Rid),
    {reply, {?true, <<>>}, Role};
handle(20001, _, _Role) ->
    ok;

%% 战斗播放完了
handle(20005, _, Role = #role{id = Rid, combat_pid = CombatPid}) when is_pid(CombatPid) ->
    combat:play_over(CombatPid, Rid),
    {ok, Role};

%% 战斗播放完了
handle(20005, _, Role = #role{id = Rid, combat_replay_pid = ReplayPid}) when is_pid(ReplayPid) ->
    combat_replay_server:play_over(ReplayPid, Rid),
    {ok, Role};
handle(20005, _, _Role) ->
    ok;

%% 退出战斗
handle(20008, _, #role{id = Rid, combat_pid = CombatPid, combat_replay_pid = ReplayPid}) ->
    case util:is_process_alive(CombatPid) of
        true ->
            case combat:quit_combat(CombatPid, Rid) of
                {false, Msg} ->
                    {reply, {?false, Msg}};
                ok ->
                    {reply, {?true, <<>>}}
            end;
        false ->
            case util:is_process_alive(ReplayPid) of
                true ->
                    combat_replay_server:quit_replay(ReplayPid, Rid);
                false ->
                    role:pack_send(Rid, 20030, {?false}),
                    role:pack_send(Rid, 20006, {?true, [], ?false, 0, 0, 0, <<>>, [], 0, 0, []})
            end,
            {reply, {?true, <<>>}}
    end;

%% 退出战斗
handle(20009, _, #role{id = Rid, combat_pid = CombatPid}) ->
    case util:is_process_alive(CombatPid) of
        true ->
            case combat:quit_combat2(CombatPid, Rid) of
                {false, Msg} ->
                    {reply, {?false, Msg}};
                ok ->
                    {reply, {?true, <<>>}}
            end;
        false ->
            {reply, {?true, <<>>}}
    end;

%% 挑战指定玩家
handle(20014, {TarRid, TarSrvId, IsProvince}, Role) ->
    case combat_pk:pk_target(Role, {TarRid, TarSrvId}, 2, IsProvince) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            put(gm_must_pk_role_id, {TarRid, TarSrvId}),
            {reply, {?true, <<>>}, NRole}
    end;

%% 同意/不同意玩家切磋请求
handle(20015, {TarRid, TarSrvId, Agree}, Role) ->
    case combat_pk:agree_pk_target(Role, {TarRid, TarSrvId}, Agree) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        ok ->
            ok
    end;

%% 确认切磋处理
handle(20016, {TarRid, TarSrvId, 1}, Role) ->
    case combat_pk:pk_target(Role, {TarRid, TarSrvId}, 3, 0) of
        {false, Reason} ->
            notice:alert(Reason),
            ok;
        {ok, NRole} ->
            {ok, NRole}
    end;
handle(20016, {TarRid, TarSrvId, _}, _Role) ->
    put(combat_pk_list, lists:keydelete({TarRid, TarSrvId}, 1, util:get(combat_pk_list, []))),
    ok;

%% 回合开始的播放完了
handle(20019, _, Role = #role{id = Rid, combat_pid = CombatPid}) when is_pid(CombatPid) ->
    combat:round_begin_play_over(CombatPid, Rid),
    {ok, Role};

%% 回合开始的播放完了
handle(20019, _, Role = #role{id = Rid, combat_replay_pid = ReplayPid}) when is_pid(ReplayPid) ->
    combat_replay_server:round_begin_play_over(ReplayPid, Rid),
    {ok, Role};
handle(20019, _, _Role) ->
    ok;

handle(20022, {Speed}, Role = #role{lev = Lev, m_vip = #m_vip{lev = VipLev}}) ->
    case combat_type_data:get_combat_speed(Speed) of
        {LimitLev, 99} when Lev >= LimitLev ->
            {sync, {?true, <<>>}, Role#role{play_speed = Speed}};
        {LimitLev, LimitVipLev} when Lev >= LimitLev orelse VipLev >= LimitVipLev ->
            {sync, {?true, <<>>}, Role#role{play_speed = Speed}};
        {LimitLev, LimitVipLev} ->
            Msg = util:fbin(?T("等级达到~w级即可开启"), [LimitLev]),
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, <<>>}, Role}
    end;

%% 测试战斗
handle(20023, {CombatType, PosInfo, MonId}, Role) ->
    case combat_lib:start_mon_combat(Role, CombatType, PosInfo, MonId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            {reply, {?true, <<>>}}
    end;

%% 加载地图完成
handle(20026, _, #role{combat_pid = CombatPid, id = Rid}) when is_pid(CombatPid) ->
    combat:finish_load_map(CombatPid, Rid),
    ok;

%% 加载地图完成
handle(20026, _, #role{combat_replay_pid = ReplayPid, id = Rid}) when is_pid(ReplayPid) ->
    combat_replay_server:load_map_finish(ReplayPid, Rid),
    ok;
handle(20026, _, _Role) ->
    ok;

%% 剧情播放完
handle(20027, _, #role{combat_pid = CombatPid}) when is_pid(CombatPid) ->
    %% combat:finish_drama(CombatPid, Rid),
    ok;

%% 重连准备好了
handle(20028, _, Role = #role{id = Rid, combat_pid = CombatPid}) when is_pid(CombatPid) ->
    combat:take_ready_when_reconnect(CombatPid, Rid),
    {reply, {?true, <<>>}, Role};
handle(20028, _, _Role) ->
    ok;

%% 观看战斗录像
handle(20029, {_ReplayId}, #role{s_event = SEvent}) when SEvent =/= 0 ->
    {reply, {?false, ?T("当前状态不能看录像")}};

%% 观看战斗录像
handle(20029, {_ReplayId}, #role{combat_pid = CombatPid}) when is_pid(CombatPid) ->
    {reply, {?false, ?T("战斗中不能观看")}};

handle(20029, {_ReplayId}, #role{combat_replay_pid = Pid}) when is_pid(Pid) ->
    {reply, {?false, ?T("已经在观看录像中")}};

handle(20029, {ReplayId}, Role = #role{id = RId, pid = RolePid, link = #link{conn_pid = ConnPid}}) ->
    case combat_replay_mgr:get_replay(ReplayId) of
        none ->
            {reply, {?false, ?T("录像已过期")}};
        CombatReplay ->
            {ok, ReplayPid} = combat_replay_server:start(RId, RolePid, ConnPid, CombatReplay),
            replay_hall:inc_play(RolePid, ReplayId),
            put(last_play_replay_id, ReplayId),
            {reply, {?true, <<>>}, Role#role{combat_replay_pid = ReplayPid}}
    end;


%% 请求是否在战斗中
handle(20030, _, #role{combat_pid = CombatPid}) when is_pid(CombatPid) ->
    {reply, {?true}};
handle(20030, _, #role{combat_replay_pid = CombatPid}) when is_pid(CombatPid) ->
    {reply, {?true}};
handle(20030, _, #role{misc = #role_misc{combat_watch_pid = Pid}}) when is_pid(Pid) ->
    {reply, {?true}};

handle(20030, _, _Role) ->
    {reply, {?false}};

%% 广播分享
handle(20034, {ReplayId, Channel, TargetName, ShareType}, Role) ->
    case role_misc:check_cd(rpc_20034, 10000) of
        true ->
            case combat_pk:share(Role, {ReplayId, Channel, TargetName, ShareType}) of
                ok ->
                    NRole = role_trigger:fire(#evt_replay_share{}, Role),
                    {reply, {?true, ?T("")}, NRole};
                {false, Reason} ->
                    {reply, {?false, Reason}}
            end;
        _ ->
            {reply, {?false, ?T("分享过于频繁...")}}
    end;

%% 观看战斗录像
handle(20036, {_ReplayId, _SrvId}, #role{s_event = SEvent}) when SEvent =/= 0 ->
    {reply, {?false, ?T("当前状态不能看录像")}};

handle(20036, {_ReplayId, _SrvId}, #role{combat_pid = CombatPid}) when is_pid(CombatPid) ->
    {reply, {?false, ?T("战斗中不能观看")}};

handle(20036, {_ReplayId, _SrvId}, #role{combat_replay_pid = Pid}) when is_pid(Pid) ->
    {reply, {?false, ?T("已经在观看录像中")}};

handle(20036, {ReplayId, SrvId}, Role = #role{id = RId, pid = RolePid, link = #link{conn_pid = ConnPid}}) ->
    case cluster_lib:call(SrvId, combat_replay_mgr, get_replay, [ReplayId]) of
        none ->
            ?ERR("reply_not_found id=~w srv=~s", [ReplayId, SrvId]),
            {reply, {?false, ?T("录像已过期")}};
        CombatReplay ->
            {ok, ReplayPid} = combat_replay_server:start(RId, RolePid, ConnPid, CombatReplay),
            cluster_lib:cast(SrvId, replay_hall, inc_play, [RolePid, ReplayId]),
            put(last_play_replay_id, {ReplayId,SrvId}),
            {reply, {?true, <<>>}, Role#role{combat_replay_pid = ReplayPid}}
    end;

%% 观战
handle(20037, {_, _}, #role{combat_pid = CombatPid}) when is_pid(CombatPid) ->
    {reply, {?false, ?T("战斗中不能观战")}};

handle(20037, {_, _}, #role{combat_replay_pid = Pid}) when is_pid(Pid) ->
    {reply, {?false, ?T("观看录像中, 不能观战")}};

handle(20037, {_, _}, #role{misc = #role_misc{combat_watch_pid = Pid}}) when is_pid(Pid) ->
    {reply, {?false, ?T("当前正在观战中")}};

handle(20037, {TargetId, TargetSrvId}, _Role = #role{play_speed = Speed, id = Rid, link = #link{conn_pid = ConnPid}, pid = Pid}) ->
    CombatPid = role_lib:call(by_id, {TargetId, TargetSrvId},{fun(R) -> {ok, R#role.combat_pid} end}),
    case util:is_process_alive(CombatPid) of
        true ->
            combat:watch_combat(CombatPid,Rid, Pid,ConnPid, Speed),
            {ok};
        false ->
            {reply, {?false, ?T("对方不在战斗中")}}
    end;

%% 退出观战
handle(20038, _, Role = #role{id = Rid, misc = Misc = #role_misc{combat_watch_pid = CombatPid}}) when is_pid(CombatPid) ->
    combat:quit_watch_combat(CombatPid, Rid),
    {ok, Role#role{misc = Misc#role_misc{combat_watch_pid = 0}}};
handle(20038, _, Role = #role{id = Rid, combat_pid = CombatPid}) when is_pid(CombatPid) ->
    combat:quit_watch_combat(CombatPid, Rid),
    {ok, Role#role{combat_pid = 0}};
handle(20038, _, _Role) ->
    %% role:pack_send(Role, 20040, {}),
    {ok};

%% 请求指定战斗类型
handle(20060, {CombatType}, Role) ->
    {ok, NRole} = combat_loop:enter(Role, CombatType),
    {ok, NRole};

%% 跳过战斗
handle(20062, {}, Role = #role{combat_pid = CombatPid}) when is_pid(CombatPid) ->
    case combat_lib:skip_combat(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        ok ->
            {reply, {?true, <<>>}}
    end;
handle(20062, {}, _Role) ->
    {ok};

%% 推送所有战斗类型 
handle(20063, {}, Role) ->
    combat_lib:push_combat_type(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.

