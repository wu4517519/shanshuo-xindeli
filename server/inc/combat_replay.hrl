%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 20. 六月 2017 17:24
%%%-------------------------------------------------------------------

-ifndef(COMBAT_REPLAY_H_H_).
-define(COMBAT_REPLAY_H_H_, 1).

-define(COMBAT_REPLAY_VER, 1).

-define(replay_share_type_pk, 1).        %% 切磋
-define(replay_share_type_plunder, 2).   %% 掠夺
-define(replay_share_type_sky_ladder, 3).%% 跨服天梯
-define(replay_share_type_arena, 4).%% 竞技场
-define(replay_share_type_guild_war, 5).%% 公会战
-define(replay_share_type_arena_elite, 6).%% 超凡段位赛
-define(replay_share_type_star_tower, 7).%% 试练塔
-define(replay_share_type_planes, 8).%% 位面
-define(replay_share_type_holiday_arena_team, 9).%% 活动组队竞技场

-record(combat_replay, {ver = ?COMBAT_REPLAY_VER, combat_type, combat_plays = [], info}).

-endif.
