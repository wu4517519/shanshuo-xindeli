%%----------------------------------------------------
%% 战斗属性计算
%%
%% @author 
%%----------------------------------------------------
-module(combat_attr).
-export([
    calc/3
]).
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("guild_skill.hrl").
-include("arena_elite.hrl").
-include("arena_cluster.hrl").
-include("arena_team.hrl").
-include("guild_war.hrl").
-include("holiday_arena_team.hrl").

%% @doc 进战斗前属性计算
-spec calc([#fight_object{}], non_neg_integer(), #role{} | #role_robot{}) -> [#fight_object{}].
calc(FOList, _CombatType, R) ->
    AttrInfo = gen_attr(R), %% 属性信息 
    do_calc(FOList, AttrInfo).

do_calc(FOList, AttrInfo) when is_list(FOList) ->
    [do_calc(FO, AttrInfo) || FO <- FOList];
do_calc(FO = #fight_object{object_type = ?FIGHT_TYPE_PARTNER, career = Career, passive_skills = PassiveSkills}, AttrInfo = [_ | _]) ->
    AttrL = lists:flatten([AL || {Career1, AL, _SIds, _AddPower} <- AttrInfo, (Career =:= Career1 orelse Career1 =:= 0)]),
    SkillIds = lists:flatten([SIds || {Career1, _AL, SIds, _AddPower} <- AttrInfo, (Career =:= Career1 orelse Career1 =:= 0)]),
    AllAddPower = lists:sum(lists:flatten([AddPower || {Career1, _AL, _SIds, AddPower} <- AttrInfo, (Career =:= Career1 orelse Career1 =:= 0)])),
    PassiveSkills0 = [skill_data:get_skill(TId) || TId <- SkillIds],
    combat_lib:add_base_attr(FO#fight_object{passive_skills = PassiveSkills ++ PassiveSkills0, guild_break_power = AllAddPower}, AttrL);
do_calc(FO, _) ->
    FO.

%% 生成属性数据[{CampType, AttrL, PassiveSkillIds}]
gen_attr(R = #role{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}) -> get_attr_info(BreakGroups, []);
gen_attr(Robot = #role_robot{m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}) -> get_attr_info(BreakGroups, []);
gen_attr(#arena_elite_role{break_groups = BreakGroups}) -> get_attr_info(BreakGroups, []);
gen_attr(#arena_cluster_f{ext = Ext}) ->
    case lists:keyfind(?arena_cluster_f_ext_break_groups, 1, Ext) of
        BreakGroups when is_list(BreakGroups) ->
            get_attr_info(BreakGroups, []);
        _ ->
            []
    end;
gen_attr(#arena_team_defense{break_groups = BreakGroups}) -> get_attr_info(BreakGroups, []);
gen_attr(#guild_war_role{break_groups = BreakGroups}) -> get_attr_info(BreakGroups, []);
gen_attr(#holiday_arena_team_defense_role{break_groups = BreakGroups}) -> get_attr_info(BreakGroups, []);
gen_attr(BreakGroups = [#guild_skill_break_group{} | _]) -> get_attr_info(BreakGroups, []);
gen_attr(AttrInfo = [_ | _]) -> AttrInfo;
gen_attr(_) -> [].

%%获得公会突破技能和属性
get_attr_info([], AttrInfo) ->
    AttrInfo;
get_attr_info([#guild_skill_break_group{career = Type, attr_formation = AttrFormation, skill_formation = {SkillId, SkillLev}} | Rest], AttrInfo) ->
    {AL, Sids, AddPower} = do_get_attr_formation(AttrFormation, [], [], 0),
    {AllSids, SkillAddPower} = case SkillLev =:= 0 orelse SkillId =:= 0 of
                  true ->
                      {Sids, 0};
                  _ ->
                      SkillPower1 =
                          case guild_skill_data:get_break_skill_power({Type, SkillLev}) of
                              SkillPower when is_integer(SkillPower) ->
                                  SkillPower;
                              _ ->
                                  0
                          end,
                      {[SkillId | Sids], SkillPower1}
              end,
    get_attr_info(Rest, [{Type, AL, AllSids, AddPower + SkillAddPower} | AttrInfo]);
get_attr_info([_ | Rest], AttrInfo) ->
    get_attr_info(Rest, AttrInfo).

%%获得属性技能对应的属性或者技能
do_get_attr_formation([], AL, Sids, AddPower) ->
    {AL, Sids, AddPower};
do_get_attr_formation([{_Id, 0} | Rest], AL, Sids, AddPower) ->
    do_get_attr_formation(Rest, AL, Sids, AddPower);
do_get_attr_formation([{Id, Lev} | Rest], AL, Sids, OldAddPower) ->
    Fun = fun(DataAttr, {ALList, SidsList}) ->
        case DataAttr of
            SkillId when is_integer(SkillId) ->
                {ALList, [SkillId | SidsList]};
            Attr when is_tuple(Attr) ->
                {[Attr | ALList], SidsList};
            _ ->
                {ALList, SidsList}
        end
          end,
    {NewALList, NewSidsList} = lists:foldl(Fun, {[], []}, guild_skill_data:get_break_attr_list_combat({Id, Lev})),
    AddPower =
        case guild_skill_data:get_break_attr_power({Id, Lev}) of
            Power when is_integer(Power) ->
                Power;
            _ ->
                0
        end,
    do_get_attr_formation(Rest, NewALList ++ AL, NewSidsList ++ Sids, AddPower + OldAddPower).
