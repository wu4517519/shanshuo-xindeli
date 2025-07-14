%%----------------------------------------------------
%% 角色登录处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_login).
-export([do/1, robot_do/1]).
-include("common.hrl").
-include("role.hrl").
-include("login.hrl").
-define(do_login, [ %% {(all:每次登录和断线重连 first:登录), Mod, Fun}
        {holiday_merge, merge_data}
        ,{holiday_rule_rank, hd_7004_2019_12_17}
        ,{holiday_rule_rank, hd_7009_2020_02_18}
        ,{holiday_role, login}
        ,{guild_member, login}
        ,{guild_quest, login}
        ,{day_goals, reward_2020_04_04}
        ,{var, login}
        ,{profile, login}
        ,{friend, login}
        ,{mail, login}
        ,{quest, login}
        ,{rank_listener, login}
        ,{drama, login}
        ,{drop_mgr, login}
        ,{assets, login}
        ,{role_buff, login}
        ,{arena, login}
        ,{role_robot, login}
        ,{feat, login}
        ,{package, login}
        ,{vip, login}
        ,{formation_lib, login}
        ,{checkin, login}
        ,{dungeon, login}
        ,{world_boss, login}
        ,{honor, login}
        ,{partner, login}
        ,{adventure, login}
%%        ,{star, login}
%%        ,{market_silver, login}
        ,{login_days, login}
        ,{month_card, login}
        ,{lev_gift, login}
        ,{shipping, login}
        ,{endless, login}
%%        ,{days_rank, login}
%%        ,{compensate, login}
        ,{escort, login}
        ,{guild_dun_lib, login}
        ,{hallows, login}
        ,{day_goals, login}
        ,{recruit_award, login}
        ,{holiday_dial, login}
        ,{sky_ladder, login}
        ,{convert, login}
        ,{misc, login}
        ,{star_gift, login}
        ,{star_tower, login}
        ,{privilege, login}
        ,{exchange, login}
%%        ,{expedition, login}
        ,{holiday_lanterm_adventure, login}
        ,{holiday_lanterm_adventure1, login}
        ,{holiday_lanterm_adventure2, login}
        ,{holiday_lanterm_adventure3, login}
        ,{invite_code, login}
        ,{invite_code_return, login}
        ,{day_goals_new, login}
        ,{hallows_look, login}
        ,{element_temple, login}
        ,{welfare, login}
        ,{holiday_boss, login}
        ,{holiday_war_order, login}
        ,{holiday_holy_eqm, login}
        ,{dungeon_heaven_lib, login}
        ,{arena_cluster, login}
        ,{holiday_accumulate, login}
        ,{partner_skin, login}
        ,{room_feat, login}
        ,{holiday_return, login}
        ,{holiday_return_sign, login}
        ,{holiday_return_feat, login}
        ,{room_grow, login}
        ,{holiday_boss_new, login}
        ,{role_auth, login}
        ,{item, login}
        ,{home, login}
        ,{home_pet_lib, login}
        ,{holiday_predict, login}
        ,{holiday_personal_gift, login}
        ,{resonate_lib, login}
        ,{resonate_extract, login}
        ,{sprite_hatch, login}
        ,{sprite_tree, login}
        ,{holiday_term_begins, login}
        ,{guild_secret_area_lib, login}
        ,{holiday_petard, login}
        ,{encounter, login}
        ,{arena_team_member, login}
        ,{holiday_merge_goal_mgr, login}
        ,{role_weekly, login}
        ,{arena_elite_war_order, login}
        ,{holiday_fire_gift, login}
        ,{charge_mall, login}
        ,{arena_peak_champion_lib, login}
        ,{holiday_personal_fire_gift, login}
        ,{holiday_return_new, login}
        ,{holiday_return_new_feat, login}
        ,{role_auth_award, login}
        ,{secret_dun, login}
        ,{holiday_lucky_dog_lib, login}
        ,{holiday_valentines, login}
        ,{partner_rand_lib, login}
        ,{planes_war_order, login}
        ,{planes, login}
        ,{formation_role_lib, login}
        ,{holiday_new_war_order, login}
        ,{partner_holy_eqm, login}
        ,{holiday_dime, login}
        ,{personal_push_gift, login}
        ,{sprite_formation, login}
        ,{holiday_new_week_card, login}
        ,{holiday_arena_team_lib, login}
        %% 最后处理
        ,{role_face, login}
        ,{role_misc, calc_power}
        ,{role_looks, login}
        ,{charge, login}
        ,{rpc_monitor, login}
    ]).

-define(do_robot_login, [ %% 机器人登录处理 中途不能有推送消息内容
        {partner, login}
        ,{role_misc, calc_power}
]).

%% @doc 角色登录处理
-spec do(#role{}) -> {ok, #role{}} | {error, Err::bitstring()}.
-ifdef(enable_gm_cmd).
do(Role) ->
    case get(role_bak) of
        undefined ->
            put(role_bak, Role), %% 记录一个还原点 方便前期测试
            put(log_debug, var:get_var(Role, other, log_debug, false));
        _ -> skip
    end,
    do_do(?do_login, Role).
-else.
do(Role) ->
    do_do(?do_login, Role).
-endif.

%% @doc 机器人登录处理
-spec robot_do(#role{}) -> #role{}.
robot_do(Role) ->
    do_do(?do_robot_login, Role).

do_do([], Role) ->
    {ok, Role};
do_do([{Mod, Fun} | T], Role) ->
    case catch Mod:Fun(Role) of
        ok ->
            do_do(T, Role);
        {ok, NRole = #role{}} ->
            do_do(T, NRole);
        NRole = #role{} ->
            do_do(T, NRole);
        _Err ->
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("登录处理失败"), util:fbin(?LS("角色[~w:~ts]登录失败，需马上上线查看处理"), [Role#role.id, Role#role.name]), _Err),
            ?ERR("角色[~w:~ts]登录时调用~w:~w时出错:~w", [Role#role.id, Role#role.name, Mod, Fun, _Err]),
            {error, <<"login error">>}
    end.
