%%%-------------------------------------------------------------------
%  副本版本转换
%% @author yzq<741287960@qq.com>
%%%-------------------------------------------------------------------
-module(guild_dun_ver).
-export([
         do/1
         ,dun_ver/1
         ,do_boss/1
         ]).

-include("common.hrl").
-include("guild_dun.hrl").

do({m_guild_dun, Ver = 1,
    FormationList, DpsList
    }
) ->
    NewVer = Ver + 1,
    FirstList = [],
    MGuildDun = {m_guild_dun, NewVer, FormationList, DpsList, FirstList},
    do(MGuildDun);
do(MGuildDun = #m_guild_dun{var = ?var_m_guild_dun}) ->
    {ok, MGuildDun};
do(MGuildDun) ->
    ?ERR("未知的旧数据:~w", [MGuildDun]),
    {ok, MGuildDun}.

dun_ver({guild_dun, Var = 1, GId, FId, MaxId, BossList, BoxAward, RankList, UnitHp, BuffLev, BuffEndTime, DayDps}) ->
    NewVar = Var + 1,
    AssembleTime = 0,
    GuildDun = {guild_dun, NewVar, GId, FId, MaxId, BossList, BoxAward, RankList, UnitHp, BuffLev, BuffEndTime, DayDps, AssembleTime},
    dun_ver(GuildDun);
dun_ver(GuildDun = #guild_dun{var = ?var_guild_dun}) ->
    {ok, GuildDun};
dun_ver(GuildDun) ->
    ?ERR("未知的旧数据:~w", [GuildDun]),
    {ok, GuildDun}.

do_boss(GuildDunRankBoss = #guild_dun_rank_boss{var = ?var_guild_dun_rank_boss, list = List}) ->
    NewList = [do_rank_ver(RankRole) || RankRole <- List],
    {ok, GuildDunRankBoss#guild_dun_rank_boss{list = NewList}};
do_boss(GuildDunRankBoss) ->
    ?ERR("未知的旧数据:~w", [GuildDunRankBoss]),
    {ok, GuildDunRankBoss}.

do_rank_ver({guild_dun_rank_role, Var = 1, Rank, RId, Name, BossId, AllDps, AvatarBid, Lev, FamilyName, FaceId, Power, Time}) ->
    LookId = 0,
    do_rank_ver({guild_dun_rank_role, Var + 1, Rank, RId, Name, BossId, AllDps, AvatarBid, Lev, FamilyName, FaceId, Power, Time, LookId});
do_rank_ver({guild_dun_rank_role, Var = 2, Rank, RId, Name, BossId, AllDps, AvatarBid, Lev, FamilyName, FaceId, Power, Time, LookId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_rank_ver({guild_dun_rank_role, Var + 1, Rank, RId, Name, BossId, AllDps, AvatarBid, Lev, FamilyName, FaceId, Power, Time, LookId, FaceUpdateTime, FaceFile});
do_rank_ver(GuildDunRankRole = #guild_dun_rank_role{var = ?var_guild_dun_rank_role}) ->
    GuildDunRankRole;
do_rank_ver(GuildDunRankRole) ->
    GuildDunRankRole.

