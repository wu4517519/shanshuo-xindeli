%%----------------------------------------------------
%% 公会战版本转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war_ver).
-export([
    do_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild_war.hrl").
-include("partner.hrl").
-include("combat.hrl").

do_ver({guild_war_sign, Gid, GroupId, SrvName, GName, DefNum, Defense, LastMatchs, AvgPower, StarTime, BuffLev, Rank, Hp, HpMax, WarLog}) ->
    do_ver({guild_war_sign, Gid, GroupId, SrvName, GName, DefNum, Defense, LastMatchs, AvgPower, StarTime, BuffLev, Rank, Hp, HpMax, WarLog, 0});
do_ver(G = #guild_war_sign{defense = Defs}) ->
    NewDefs = [do_role_ver(R)||R<-Defs],
    G#guild_war_sign{defense = NewDefs}.
do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo}) ->
    do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo, 0});
do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
    RelicDefCount, HId, HLev, HSkillLev}) ->
    HallowsLookId = 0,
    HallowsLucky = 0,
    HallowsSeal = 0,
    HallowsAllLookIds = [],
    Extra = [],
    do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
        RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra});
do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
    RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra}) ->
    LookId = 0,
    do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
        RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra, LookId});
do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
    RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra, LookId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
        RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra, LookId, FaceUpdateTime, FaceFile});
do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
    RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra, LookId, FaceUpdateTime, FaceFile}) ->
    BreakGroups = [],
    do_role_ver({guild_war_role, Pos, Id, Name, Lev, Fce, Power, FType, FLev, WarScore, Star, Defense, Hp, HpMax, Status, DefCount, DefLog, Count, RepalyInfo,
        RelicDefCount, HId, HLev, HSkillLev, HallowsLookId, HallowsLucky, HallowsSeal, HallowsAllLookIds, Extra, LookId, FaceUpdateTime, FaceFile, BreakGroups});
do_role_ver(GR = #guild_war_role{defense = Defs, def_log = DefLogs}) ->
    NewDefs = [{Pos, to_guild_partner(R)}||{Pos, R}<-Defs],
    NewDefLogs = [to_guild_role_log(Log) || Log<-DefLogs],
    GR#guild_war_role{defense = NewDefs, status = 0, def_log = NewDefLogs}.

to_guild_partner({guild_war_partner, Id, Bid, Lev, Star, BreakLev, BaseAttr, AllAttr, Skills, BreakSkills, SetSkills}) ->
    to_guild_partner({guild_war_partner, Id, Bid, Lev, Star, BreakLev, BaseAttr, AllAttr, Skills, BreakSkills, SetSkills, []});
to_guild_partner(G = #guild_war_partner{}) -> G;
to_guild_partner(#partner{bid = Bid, id = PId, use_skin = UseSkin, lev = Lev, break_lev = BreakLev, star = Star, set_skills = SetSkill, base_attr = BaseAttr, all_attr = AllAttr, skills = Skills, break_skills = BreaksSkills}) ->
    #guild_war_partner{ext_data = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], bid = Bid, id = PId, lev = Lev, break_lev = BreakLev, star = Star, set_skills = SetSkill, base_attr = BaseAttr, all_attr = AllAttr, skills = Skills, break_skills = BreaksSkills}.

to_guild_role_log({guild_war_role_log, Id, Name, Lev, Face, Power, FormationType, FormationLev, Time, RepalyId, Result, Hp, Defense}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    to_guild_role_log({guild_war_role_log, Id, Name, Lev, Face, Power, FormationType, FormationLev, Time, RepalyId, Result, Hp, Defense, FaceUpdateTime, FaceFile});
to_guild_role_log(G = #guild_war_role_log{}) -> G.