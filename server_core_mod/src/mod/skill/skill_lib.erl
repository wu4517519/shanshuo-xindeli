%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 02. 三月 2017 11:14
%%%-------------------------------------------------------------------
-module(skill_lib).

-include("skill.hrl").
-include("attr.hrl").
-include("common.hrl").
%% API
-export([
        split_skills/1
        ,skill_attrs/2
        ,min_play_time/1
        ,get_eqm_passive_skill/1
        ,is_normal_skill/1
        ,is_eqm_passive_skill/1
        ,is_passive_skill/1
        ,skill_group/1
        ,skill_lev/1
        ,transfer_skill/3
        ,has_bless_effect/1
        ,skill_cd/1
        ,convert_data/1
        ,is_continue_attack_skill/1
        ,next_skill_id/1
        ,skill_power/1
        ,sort_skill_by_priority/1
]).

convert_data(Skills) -> 
    [skill_data:get_skill(element(2, Skill)) || Skill <- Skills].

%% 判断这个技能是否有庇佑效果
has_bless_effect(#skill_data{effect_list = EffectList}) ->
    lists:any(fun(EId) ->
        #effect_data{effect_type = EffectType} = skill_data:get_effect(EId),
        EffectType =:= bless_ally
   end, EffectList).

%% 是否是连击技能
is_continue_attack_skill(SkillId) when is_integer(SkillId) ->
    SkillData = skill_data:get_skill(SkillId),
    is_continue_attack_skill(SkillData);

is_continue_attack_skill(#skill_data{effect_list = EffectList}) ->
    lists:any(fun(EId) ->
        #effect_data{effect_type = EffectType} = skill_data:get_effect(EId),
        EffectType =:= continue_attack
    end, EffectList).

skill_lev(SkillId) ->
    #skill_data{level = Lev} = skill_data:get_skill(SkillId),
    Lev.

skill_cd(SkillId) ->
    #skill_data{cd = Cd} = skill_data:get_skill(SkillId),
    Cd.

skill_group(SkillId) ->
    #skill_data{group = Group} = skill_data:get_skill(SkillId),
    Group.

%% @doc 将技能分为主动技能和被动技能
-spec split_skills([integer()]) -> {[integer()], [integer()]}.

split_skills(SkillIds) ->
    lists:partition(fun is_active_skill/1, SkillIds).

%% @doc 技能被动加的属性
-spec skill_attrs(pos_integer(), [integer()]) -> list().
skill_attrs(Lev, SkillIds) ->
    Skills = exclude_skills(SkillIds),
    Fun = fun(Id) ->
        #skill_data{add_attr = Attr} = skill_data:get_skill(Id),
        [do_calc_skill_attr(I, Lev) || I <- Attr]
    end,
    lists:flatten([Fun(Id) || {_, Id} <- Skills]).
do_calc_skill_attr({lev, AttrName, Ratio, Val}, Lev) ->
    {AttrName, round(Lev * Ratio / 1000 + Val)};
do_calc_skill_attr(Attr, _Lev) ->
    Attr.

exclude_skills(SkillIds) ->
    Skills = [{skill_group(SkillId), SkillId} || SkillId <- SkillIds],
    case lists:keymember(70102, 1, Skills) of 
        true -> lists:keydelete(70007, 1, Skills);  %% 存在灵巧 不计算迅捷
        _ -> Skills 
    end.

get_eqm_passive_skill(PassiveSkills) ->
    [Data || Data = #skill_data{type = eqm_passive_skill} <- PassiveSkills].

%% @doc 获取技能最小播放时间

min_play_time(SkillId) ->
    #skill_data{min_play_time = MinPlayTime} = skill_data:get_skill(SkillId),
    MinPlayTime.

next_skill_id(SkillId) ->
    #skill_data{next_id = NextId} = skill_data:get_skill(SkillId),
    NextId.


skill_power(SkillIds) ->
    Skills = exclude_skills(SkillIds),
    lists:sum([begin #skill_data{power = Power} = skill_data:get_skill(Id), Power end || {_, Id} <- Skills]).

is_eqm_passive_skill(SkillId) when is_integer(SkillId) ->
    SkillData = skill_data:get_skill(SkillId),
    is_eqm_passive_skill(SkillData);
is_eqm_passive_skill(#skill_data{type = Type}) ->
    Type =:= eqm_passive_skill.

is_passive_skill(SkillId) ->
    #skill_data{type = Type} = skill_data:get_skill(SkillId),
    Type =:= passive_skill.

%% 被动技能转换技能
transfer_skill(ActiveSkills, PassiveSkills, SkillGroups) ->
    SkillsData = [skill_data:get_skill(AId) || AId <- ActiveSkills],
    Fun = fun(PId, {Acc, Acc2}) ->
        case skill_data:get_skill(PId) of
            #skill_data{skill_changed = SkillChangeds} when is_list(SkillChangeds) ->
                Fun = fun({OldGroup, NewGroup}, {T1, T2}) ->
                    NewT2 = list_util:list_replace(OldGroup, NewGroup, T2),
                    case lists:keyfind(OldGroup, #skill_data.group, T1) of
                        false -> {T1, NewT2};
                        S1 = #skill_data{level = Lev} ->
                            NewSkillId = skill_data:get_skill_id_by_group(NewGroup, Lev),
                            S2 = skill_data:get_skill(NewSkillId),
                            {list_util:list_replace(S1, S2, T1), NewT2}
                    end
                end,
                lists:foldl(Fun, {Acc, Acc2}, SkillChangeds);
            _ -> {Acc, Acc2}
        end
          end,
    lists:foldl(Fun, {SkillsData, SkillGroups}, PassiveSkills).

%% @doc 技能排序
-spec sort_skill_by_priority(list()) -> list().
sort_skill_by_priority(SkillIds) ->
    do_sort_skill_by_priority(SkillIds, 1, false, []).
do_sort_skill_by_priority([], _Idx, true, L) ->
    L1 = util:keys_sort([{asc,2},3], L),
    [SkillId || {SkillId, _, _} <- L1];
do_sort_skill_by_priority([], _Idx, _Flag, L) ->
    [SkillId || {SkillId, _, _} <- L];
do_sort_skill_by_priority([SkillId | T], Idx, Flag, L) ->
    #skill_data{priority = Priority} = skill_data:get_skill(SkillId),
    NewFlag = Flag orelse Priority =/= 0,
    do_sort_skill_by_priority(T, Idx + 1, NewFlag, [{SkillId, Idx, Priority} | L]).

%% .....................................internal............................

is_normal_skill(0) -> false;
is_normal_skill(SkillId) ->
    #skill_data{is_normal_skill = IsNormalSkill} = skill_data:get_skill(SkillId),
    IsNormalSkill =:= ?true.

is_active_skill(SkillId) ->
    #skill_data{type = Type} = skill_data:get_skill(SkillId),
    Type =:= active_skill.
