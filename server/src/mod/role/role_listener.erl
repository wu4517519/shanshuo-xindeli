%%----------------------------------------------------
%% @doc 事件监听接口
%% Role命名按1、2、3..N
%% @author cayleung@gmail.com
%% @end
%%----------------------------------------------------
-module(role_listener).
-export([
    ready/1
    , disconnect/1
    %% 下面的可由触发器侦听
    , lev_up/2
    , vip_lev_up/2

    , is_already_login/1
]
).
%-define(debug, 1).
-include("common.hrl").
-include("role.hrl").
-include("role_online.hrl").
-include("trigger.hrl").
-include("login.hrl").
-include("assets.hrl").
-include("pos.hrl").
-include("skill.hrl").
-include("var.hrl").
-include("timer.hrl").
-include("role_misc.hrl").
-include("vip.hrl").

%% {all|first, Mod, Fun}
-define(ready_list, [
        {all, assets, ready}
        ,{all, sns_black, ready}
        ,{all, role_lib, push_base_info}
        ,{all, role_lib, push_assets}
        ,{all, role_lib, push_holiday_assets}
        ,{all, say, ready}
        ,{all, combat, role_login}
        ,{first, quest, ready}
        ,{all, drama, ready}                 % 该步一定要放在战斗后面
        %%  ,{all, exchange, login}
        ,{all, charge, ready}
        ,{all, map_lib, role_online}
        ,{all, guild_merge, push_flag}
        ,{all, arena_champion, ready}
        ,{all, endless, ready}
        ,{all, escort, ready}
        ,{all, star, login}
        ,{all, guild_dun_lib, ready}
        ,{all, recruit, login}
        ,{all, hallows, ready}
        ,{all, privilege, ready}
        ,{all, sky_ladder, ready}
%%        ,{all, dungeon, ref_holiday_hd_3010_func_drop}
        ,{all, day_goals, do_bug_ref}
        ,{all, arena_elite_lib, login}
        ,{all, holiday_dial2, login}
        ,{all, guild_member, ready}
        ,{all, holiday_return, ready}
        ,{all, room_bbs, login}
        %% ,{all, adventure_mine, ready}
%%        ,{all, holiday_petard, ready}
        ,{all, rpc_monitor, ready}

        %% 最后处理
        ,{all, role_lib, push_main}
        ,{all, role_lib, push_setname}
    ]).

%% @spec init(Role) -> NewRole
%% Role = role()
%% NewRole = role()
%% @doc 客户端加载完毕准备进入事件回调
ready(Role) ->
    do_ready(?ready_list, Role, get(ready_ok)).
do_ready([], Role, _ReadyOk) ->
    put(ready_ok, true),
    misc_rpc:send_10995(Role),
    misc_rpc:send_10996(Role),
    role:redirect(Role, 13000, {}),
    %% role:apply(async, self(), {dungeon, check_hook, []}),
    erlang:send_after(2000, self(), {apply_async, {dungeon, check_hook, []}}),
    erlang:send_after(2000, self(), {apply_async, {holiday_petard, ready, []}}),    %% 确保客户端配置加载成功后再推送红包情况
    erlang:send_after(2000, self(), {apply_async, {voting_mgr, ready, []}}),
    erlang:send_after(2000, self(), {apply_async, {charge_mall, ready, []}}),       %% 商业区红点登录时主动推送
    erlang:send_after(2000, self(), {apply_async, {holiday_return_new, ready, []}}),    %% 确保客户端配置加载成功后再推送回归红包情况
    erlang:send_after(2000, self(), {apply_async, {day_goals_new, gm_update_quest_2019_12_19, []}}),    %% 确保客户端配置加载成功后再推送回归红包情况
    erlang:send_after(2000, self(), {apply_async, {holiday_time_award, ready, []}}),    %% 确保客户端配置加载成功后再定时领奖情况
    erlang:send_after(3000, self(), {apply_async, {partner_holy_eqm, fire, [login]}}),    %% 确保客户端配置加载成功后再定时领奖情况
    erlang:send_after(3000, self(), {apply_async, {holiday_role_push, push, []}}),    %% 确保客户端配置加载成功后再定时领奖情况
    erlang:send_after(5000, self(), {apply_async, {log_group_power, login, []}}),    %% 计算量比较多 登录流程走完后 再上报战力成长日志
    {ok, Role#role{is_in_backstage = false}};
do_ready([{Label, Mod, Fun} | T], Role, ReadyOk) when Label =:= all orelse ReadyOk =:= undefined ->
    case catch Mod:Fun(Role) of
        ok -> do_ready(T, Role, ReadyOk);
        {ok, NRole = #role{}} -> do_ready(T, NRole, ReadyOk);
        NRole = #role{} -> do_ready(T, NRole, ReadyOk);
        _Err ->
            ?ERR("角色[~w:~ts]客户端通知准备时处理失败:~w, ~w,~w,~w", [Role#role.id, Role#role.name, _Err, Label, Mod, Fun]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("准备处理失败"), util:fbin(?LS("角色[~w:~ts]登录失败，需马上上线查看处理"), [Role#role.id, Role#role.name]), _Err),
            {error, ?T("准备失败")}
    end;
do_ready([_ | T], Role, ReadyOk) ->
    do_ready(T, Role, ReadyOk).

%% @doc 是否第一次登陆
is_already_login(Role) ->
    case already_login_label(Role) of
        true ->
            true;
        _ ->
            false
    end.

%% @doc 获取第一次登录标识
already_login_label(_Role) ->
    get(already_login).

%% @spec disconnect(Role) -> NewRole
%% Role = role()
%% NewRole = role()
%% @doc 角色断开连接
%% <div>注意:断开连接角色不会立即下线</div>
disconnect(Role) ->
    {ok, Role2} = combat:disconnect(Role),
    say_subtitle:leave(Role),
    Role3 = combat_replay_server:disconnect(Role2),
    case Role#role.misc of
        #role_misc{combat_watch_pid = CombatWatchPid} when is_pid(CombatWatchPid) ->
            combat:quit_watch_combat(CombatWatchPid, Role#role.id);
        _ -> ok
    end,
    {ok,Role4} = var:calc_online_time(Role3), %% @todo 断线时处理累计时间，预防统计的时间比玩家记录的时间偏差过大
    Role4#role{is_in_backstage = false, is_online = 0}.

%% 角色升级处理 apply(Mod, Fun, [OldRole, Role | Args]).
-define(lev_up_fun_list, [
%%       {market_silver, level_up, []}
       {drama, level_up, []}
       ,{role_looks, level_up, []}
       ,{partner_holy_eqm, fire, [lev]}
       ,{world_lev, level_up, []}
       ,{hallows, level_up, []}
       ,{holiday_dime, level_up, []}
%%       ,{expedition, level_up, []}
       ,{hallows_look, level_up, []}
       ,{arena_cluster, level_up, []}
       ,{charge_mltest_return, level_up, []}
]).
%% @doc 升级时触发：经脉、技能、任务成就等
-spec lev_up(OldRole :: #role{}, Role :: #role{}) -> NewRole :: #role{}.
lev_up(OldRole = #role{lev = OldLev}, Role = #role{pid = RolePid, lev = Lev}) when Lev > OldLev ->
    Role0 = do_lev_award(Role, OldLev, Lev),
    role:pack_send({role_pid, RolePid}, 10344, {OldLev, Lev}),

    Role1 = do_lev_up(?lev_up_fun_list, OldRole, Role0),
    Role2 = recruit:fire(Role1),
    Role3 = day_goals:do_ref2(Role2, evt_levup, 0, 0),
    Role4 = formation_lib:fire(Role3),
    Role5 = shipping:fire(Role4),
    Role6 = lev_gift:level_up(Role5),
    Role7 = resonate_lib:lev_fire(Role6),
    Role8 = sprite_hatch:fire(Role7),
    Role9 = encounter:level_up(OldLev, Role8),
    Role10 = charge_mall:ref_point(Role9),
    Role11 = planes:level_up(Role10, Lev, OldLev),
    Role12 = cystal_resonate:fire(Role11),
    Role13 = gift_trigger:fire(Role12, lev_equal, []),
    LastRole = role_trigger:fire([#evt_levup{old_lev = OldLev, lev = Lev}, #r_evt_role_lev{}], Role13),

    role_lib:push_base_info(LastRole),   %% 推送角色基础信息
    role_lib:push_assets(LastRole), %% 推送角色资产
    friend:save_info(LastRole), %% 升级推送给好友
    invite_code:sync_info(LastRole),
    log:save(uplev, {LastRole}),
    role_query:sync_cache(LastRole),
    guild_member:update(LastRole, sync),
    arena_mgr:sync_role(LastRole, lev),
    arena_champion_mgr:sync_role(Role, lev),
    sky_ladder_mgr:sync_role(Role, lev),
    primus:sync_role(LastRole),
    questionnaire:push_status(LastRole),
    holiday_fire_gift:fire(LastRole),
    LastRole1 = holiday_fire_gift:push_point(LastRole),
    LastRole1;
lev_up(_OldRole, Role) ->
    Role.

do_lev_award(Role, OldLev, Lev) ->
    Levlist = lists:seq(OldLev+1, Lev),
    case lists:flatten([role_career_data:get_lev_award(Id)||Id <-  Levlist]) of
        [] ->
            Role;
        Award ->
            Gain = format:val_to_gain(Award, role_lev_up),
            case role_gain:do(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, <<"升级奖励"/utf8>>, util:fbin(?T("角色升级奖励, 升级前等级~w 升级后登记~w"), [OldLev, Lev])),
                    NRole;
                _ ->
                    Role
            end
    end.

do_lev_up([], _OldRole, Role) ->
    Role;
do_lev_up([{Mod, Fun, Args} | T], OldRole, Role) ->
    case catch apply(Mod, Fun, [OldRole, Role | Args]) of 
        {ok, NRole} ->
            do_lev_up(T, OldRole, NRole);
        ok ->
            do_lev_up(T, OldRole, Role);
        _Err ->
            ?ERR("角色[~ts]升级处理[~w,~w]出错:~w", [Role#role.name, Mod, Fun, _Err]),
            server_monitor:error(?error_uplev),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("升级处理失败"), util:fbin(?LS("角色[~w:~ts]升级处理失败，需马上上线查看处理"), [Role#role.id, Role#role.name]), _Err),
            do_lev_up(T, OldRole, Role)
    end.

%% 角色升级处理 apply(Mod, Fun, [OldRole, Role | Args]).
-define(vip_lev_up_fun_list, [
]).
%% @doc VIP升级处理
-spec vip_lev_up(OldRole::#role{}, Role::#role{}) -> #role{}.
vip_lev_up(OldRole = #role{m_vip = #m_vip{lev = OldLev}}, Role = #role{m_vip = #m_vip{lev = NewLev}}) when NewLev > OldLev ->
    dungeon:push_base(Role),
    Role1 = do_vip_lev_up(?vip_lev_up_fun_list, OldRole, Role),
    NewRole = role_looks:activate(Role1),
    invite_code:sync_info(NewRole),
    NewRole;
vip_lev_up(_OldRole, Role) -> 
    Role.

do_vip_lev_up([], _OldRole, Role) ->
    Role;
do_vip_lev_up([{Mod, Fun, Args} | T], OldRole, Role) ->
    case catch apply(Mod, Fun, [OldRole, Role | Args]) of 
        {ok, NRole} ->
            do_vip_lev_up(T, OldRole, NRole);
        ok ->
            do_vip_lev_up(T, OldRole, Role);
        _Err ->
            ?ERR("角色[~ts]VIP升级处理[~w,~w]出错:~w", [Role#role.name, Mod, Fun, _Err]),
            server_monitor:error(?error_upviplev),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("VIP升级处理失败"), util:fbin(?LS("角色[~w:~ts]VIP升级处理失败，需马上上线查看处理"), [Role#role.id, Role#role.name]), _Err),
            do_vip_lev_up(T, OldRole, Role)
    end.
