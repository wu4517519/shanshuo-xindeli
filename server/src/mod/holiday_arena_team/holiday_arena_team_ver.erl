%%----------------------------------------------------
%% 组队活动玩法版本转换
%%
%% @author liufenglin/240039421@qq.com
%%----------------------------------------------------
-module(holiday_arena_team_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_arena_team.hrl").

%%版本转换
do({m_holiday_arena_team, Ver = 1, Period, AwardLists, OldData}) ->
    RefCount = 0,
    AtkDefens = [],
    DefDefens = [],
    EndTime = 0,
    IsEnter = 0,
    do({m_holiday_arena_team, Ver + 1, Period, AwardLists, OldData, RefCount, AtkDefens, DefDefens, EndTime, IsEnter});
do({m_holiday_arena_team, Ver = 2, Period, AwardLists, OldData, RefCount, AtkDefens, DefDefens, EndTime, IsEnter}) ->
    IsMail = 0,
    do({m_holiday_arena_team, Ver + 1, Period, AwardLists, OldData, RefCount, AtkDefens, DefDefens, EndTime, IsEnter, IsMail});
do(Data = #m_holiday_arena_team{ver = ?m_holiday_arena_team_ver, atk_defens = AtkDeFens, def_defens = DefDefFens}) ->
    NewAtkDeFens = [do_defens(SingAtkDeFen) || SingAtkDeFen <- AtkDeFens],
    NewDefDefFens = [do_defens(SingDefDeFen) || SingDefDeFen <- DefDefFens],
    {ok, Data#m_holiday_arena_team{atk_defens = NewAtkDeFens, def_defens = NewDefDefFens}};
do(Data) ->
    ?ERR("活动组队竞技场数据版本转换未知旧数据:~w", [Data]),
    {ok, Data}.

%%转换进攻方数据或者防守方数据结构
do_defens({holiday_arena_team_defense_role, Id, Name, FaceId, Power, AvatarBid, Lev, Pos, IsLeader, Rank, Score,
    ScoreLev, FaceUpdateTime, FaceFile, FormationType, HallowsId, HallowsLev, HallowsSkillLev, PartnerInfos, HallowsLookId, HallowsLucky,
    HallowsSeal, HallowsAllLookIds, HallowRefine, SpriteLev, SpriteBreakLev, SpriteAttr, Sprites, Ext}) ->
    BreakGroups = [],
    do_defens({holiday_arena_team_defense_role, Id, Name, FaceId, Power, AvatarBid, Lev, Pos, IsLeader, Rank, Score,
        ScoreLev, FaceUpdateTime, FaceFile, FormationType, HallowsId, HallowsLev, HallowsSkillLev, PartnerInfos, HallowsLookId, HallowsLucky,
        HallowsSeal, HallowsAllLookIds, HallowRefine, SpriteLev, SpriteBreakLev, SpriteAttr, Sprites, Ext, BreakGroups});
do_defens(Data = #holiday_arena_team_defense_role{}) ->
    Data;
do_defens(Data) ->
    ?ERR("组队活动玩法队伍成员数据转换失败"),
    Data.