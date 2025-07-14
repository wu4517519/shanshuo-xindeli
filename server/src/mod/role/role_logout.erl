%%----------------------------------------------------
%% 角色退出处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_logout).
-export([do/1, logout/1, set_online/1, set_offline/1]).
-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("login.hrl").
-define(do_logout, [ %% 角色退出处理
        {var, logout}
        ,{friend, logout}
        ,{guild_member, logout}
        ,{drop_mgr, logout}
        ,{role_robot, logout}
        ,{adventure, logout}
        ,{mail, logout}
%%        ,{market_silver, logout}
        ,{invite_code, logout}
        ,{invite_code_return, logout}
        ,{rpc_monitor, logout}
        ,{holiday_personal_gift, logout}
        ,{arena_team_member, logout}
        ,{role_weekly, logout}
        ,{role_auth_visitors, login_out}
        ,{sprite_tree, login_out}
        ,{role_replay_timer, del_all_timer_replay}
        ,{cystal_resonate, logout}
        ,{log_group_power, logout}
        ,{holiday_arena_team_lib, login_out}
        ,{?MODULE, logout}
    ]).

-define(online_list, [ %% 角色上线处理
        {getui, online}
        ,{dungeon, online}
]).

-define(offline_list, [ %% 角色下线处理
        {getui, offline}
        ,{dungeon, offline}
]).

%% @doc 角色退出处理
-spec do(#role{}) -> #role{}.
do(Role) ->
    NRole = set_offline(Role),
    do_do(?do_logout, logout, NRole).

%% @doc 角色上线处理
-spec set_online(#role{}) -> #role{}.
set_online(Role = #role{misc = Misc = #role_misc{is_do_online = ?false}}) ->
    do_do(?online_list, online, Role#role{misc = Misc#role_misc{is_do_online = ?true}});
set_online(Role) ->
    Role.

%% @doc 角色下线处理
-spec set_offline(#role{}) -> #role{}.
set_offline(Role = #role{misc = Misc = #role_misc{is_do_online = ?true}}) ->
    do_do(?offline_list, offline, Role#role{misc = Misc#role_misc{is_do_online = ?false}});
set_offline(Role) ->
    Role.

%% @doc 角色登出
logout(Role = #role{login = Login}) ->
    Role2 = Role#role{
        login = Login#login{logout_time = date:unixtime()}
        ,is_online = ?false
    },
    Role3 = room_bbs:calc_bbs_info(Role2),
    log:save(logout, {Role}),
    log:save(logout_role_info, {Role}),
    holiday_arena_team_mgr:sync_role(Role3, off_line),
    case get(role_power_log_sub) of
        true ->
            log:save(role_power_info, {Role3});
        _ ->
            skip
    end,
    Role3.

do_do([], logout, Role) ->
    end_do(Role);
do_do([], _Flag, Role) ->
    Role;
do_do([{Mod, Fun} | T], Flag, Role) ->
    case catch Mod:Fun(Role) of
        ok ->
            do_do(T, Flag, Role);
        {ok, NRole = #role{}} ->
            do_do(T, Flag, NRole);
        NRole = #role{} ->
            do_do(T, Flag, NRole);
        _Err -> %% 无视一切出错 退出还得继续
            ?ERR("角色[~w:~ts]在操作[~w]时调用~w:~w时出错:~w", [Role#role.id, Role#role.name, Flag, Mod, Fun, _Err]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("退出处理失败"), util:fbin(?LS("角色[~w:~ts]退出处理异常"), [Role#role.id, Role#role.name]), _Err),
            do_do(T, Flag, Role)
    end.
-ifdef(enable_gm_cmd).
end_do(Role) ->
    case get(role_bak_flag) =:= true orelse var:get_var(Role, other, role_bak_flag) =:= 1 of
        true -> (get(role_bak))#role{link = Role#role.link};  %% 不存档处理 方便前期测试
        _ -> Role
    end.
-else.
end_do(Role) -> Role.
-endif.
