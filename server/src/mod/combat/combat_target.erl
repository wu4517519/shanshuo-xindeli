%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 22. 十二月 2016 15:25
%%%-------------------------------------------------------------------

-module(combat_target).

-include("combat.hrl").

%% API
-export([select_targets/7, select_skill_target/2, select_skill_target/3,all_ally_objects/1, other_ally/1,
    random_all_expect/1 ,reset_skill_target/3, is_ally/2, all_alive_enemy/1, ally_dead_num/1, all_dead_num/0,
    other/1, is_enemy/2]).

-export([init_skill_targets_be_selected/0, is_a/1, is_b/1, is_boss/1]).

-export([all_alive_ally_object/1, all_alive_enemy_object/1, all_alive_ally/1, all_enemy/1, all_ally/1, all_dead_ally_can_revive/1]).

-export([get_empty_pos/1, logic_pos/1, ui_pos/2, range_pos/1]).
-export([ally_target_by/5]).


-define(REDUCE_DEF_BUFF_GROUP, 3202).  %% 破甲的buff组id

%% @doc 选择效果目标
-spec select_targets(APos::integer(), TPos::integer(), SkillId::pos_integer(), EffectBid::pos_integer(), TargetType::atom(), TargetNum::integer(), by_active | by_passive) -> Targets::[integer()].

select_targets(_APos, 31, _SkillId, _EffectBid, _TargetType, _TargetNum, _ActiveOrPassive) ->
    [];
select_targets(_APos, 32, _SkillId, _EffectBid, _TargetType, _TargetNum, _ActiveOrPassive) ->
    [];
select_targets(_APos, 41, _SkillId, _EffectBid, _TargetType, _TargetNum, _ActiveOrPassive) ->
    [];
select_targets(_APos, 42, _SkillId, _EffectBid, _TargetType, _TargetNum, _ActiveOrPassive) ->
    [];
select_targets(APos, TPos, SkillId, EffectBid, TargetType, TargetNum, ActiveOrPassive) ->
    #effect_data{extra_param = ExtraParam} = skill_data:get_effect(EffectBid),
    DieContinue = list_util:keyfind(all_enemy_die_continue, ExtraParam, false),
    case all_alive_enemy(APos) of 
        [] when TargetType =/= last_target andalso TargetType =/= self andalso DieContinue =/= true -> 
            ?COMBAT_INFO("目标已全部死亡:~w t_pos:~w target_type:~w", [APos, TPos, TargetType]),
            [];
        _ ->
            case APos > 30 andalso all_alive_ally(APos) == [] of
                true ->
                    ?COMBAT_INFO("己方已全部死亡:~w t_pos:~w target_type:~w", [APos, TPos, TargetType]),
                    [];
                _ ->
                    NoSaveTarget = list_util:keyfind(now_save_target, ExtraParam, false),
                    combat_dict:set_now_skill_select(SkillId),
                    ?COMBAT_INFO("~w select_targets tpos=~w skill=~w effect=~w ActiveOrPassive=~w", [APos, TPos, SkillId, EffectBid, ActiveOrPassive]),
                    case lists:keyfind(confusion, #combat_buff.buff_result_type, combat_buff:get_buff_list(APos)) of
                        #combat_buff{buff_result = BuffResult} when TPos > 0 andalso ActiveOrPassive =:= by_active -> %% 混乱状态下
                            TargetIsDead = combat_util:is_dead(TPos),
                            IsAlly = not lists:member(TPos, combat_target:all_enemy(APos)),
                            ?COMBAT_INFO("~w 自己中了混乱:~w pos=~w skill=~w effect_id=~w target_dead=~w IsAlly=~w", [APos, BuffResult, TPos, SkillId, EffectBid, TargetIsDead, IsAlly]),
                            case list_util:keyfind(hurt_target, BuffResult, 0) of 
                                1 when IsAlly andalso not TargetIsDead ->
                                    [TPos];
                                1 -> %% 强制友方目标
                                    case util:rand_list(combat_target:other_ally(APos)) of
                                        undefined -> [];
                                        TPos2 -> [TPos2]
                                    end;
                                _ ->
                                    case TargetIsDead of 
                                        true ->
                                            NewTPos = combat_target:random_all_expect(APos),
                                            util:if_true(NewTPos =:= undefined, [], [NewTPos]);
                                        _ ->
                                            [TPos]
                                    end
                            end;
                        _ ->
                            TargetByBuff = list_util:keyfind(combat_target_by_buff_group, ExtraParam, false),
                            put(arge_for_target_by_revanche, TargetByBuff),
                            Targets0 = select_targets_(APos, TPos, SkillId, TargetType, TargetNum),
                            erase(arge_for_target_by_revanche),
                            Targets = [Pos || Pos <- Targets0, Pos < 30], %% 防止选到神器
                            %% 被动技能触发的效果不保存在上次目标中
                            %% 如果中间触发了被动
                            case TargetType =:= last_target orelse ActiveOrPassive =:= by_active of
                                true when NoSaveTarget =/= true ->
                                    combat_dict:save_last_targets(Targets),
                                    save_skill_targets_be_selected(Targets);
                                _ -> pass
                            end,
                            Targets
                    end
            end
    end.


%% @doc 选择技能选中目标, 在使用技能的时候，如果TPos是0 ，则需要选择
%% TPos 为0时表示没有可以选择的目标
-spec select_skill_target(Pos::integer(), SkillId::integer()) -> TPos::integer().

select_skill_target(Pos, SkillId) ->
    select_skill_target(Pos, SkillId, []).

%% mon ai 也会有个优选目标，AiTargets这个优先级最高
select_skill_target(Pos, SkillId, AiTargets) ->
    #skill_data{target = Target, best_target = Best, trigger_param = Trigger, effect_list = [EffectId | _]} = skill_data:get_skill(SkillId),
    EffTargetType = case Trigger of
        {select_target, TargetType} -> TargetType;
        _ ->
            #effect_data{target_type = EffTargetTypeT} = skill_data:get_effect(EffectId),
            EffTargetTypeT
    end,
    combat_dict:set_now_skill_select(SkillId),
    case select_skill_target_(Pos, Target, Best, EffTargetType, AiTargets) of
        [TPos | _] ->
            TPos;
        _Ret ->
            ?COMBAT_INFO("select skill target error pos ~w skill_id ~w ~w select_pos=~w",[Pos, SkillId, Target, _Ret]),
            0
    end.


reset_skill_target(APos, TPos, TargetNum) ->
    case is_enemy(APos, TPos) of
        true ->
            %% 召唤出一面山魁生命上限88%的护盾，护盾状态下，敌方所有技能只能以山魁为目标，同时多目标效果也只会落到山魁身上
            case enemy_has_taunt_shield(APos) of
                [] -> {APos, TPos, TargetNum};
                Enemys ->
                    {APos, lists:min(Enemys), 1}
            end;
        false ->
            {APos, TPos, TargetNum}
    end.

%% 所有活着的单位除了Pos 随机
random_all_expect(Pos) ->
    util:rand_list(lists:delete(Pos, all_alive())).


%% 存一个技能的多个效果的所有目标

skill_targets_be_selected() ->
    case combat_dict:skill_targets_be_selected() of
        undefined ->
            combat_dict:pop_last_targets();
        Targets -> Targets
    end.

save_skill_targets_be_selected(Targets) ->
    case combat_dict:skill_targets_be_selected() of
        undefined ->
            combat_dict:save_skill_targets_be_selected(Targets);
        OldTargets ->
            combat_dict:save_skill_targets_be_selected(Targets ++ OldTargets)
    end.

init_skill_targets_be_selected() ->
    combat_dict:clean_skill_targets_be_selected().

%% 找己方的空位置，如果一个位置有死亡的单位，这个位置也不是空的
get_empty_pos(APos) ->
    case is_a(APos) of
        true ->
            all_a_pos() -- combat_dict:all_a();
        false ->
            all_b_pos() -- combat_dict:all_b()
    end.



%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%.........................................%%%%%%%%%
%% @doc  优先 AITarget 然后 BestTarget

select_skill_target_(Pos, Target, BestTarget, EffTargetType, []) ->
    select_target_by_besttarget(Pos, Target, BestTarget, EffTargetType, 1);
select_skill_target_(_Pos, _Target, BestTarget, _EffTargetType, AiTarget) ->
    select_target_by_aitarget(BestTarget, AiTarget).

%% @doc 根据ai表里面的技能目标，选目标

select_target_by_aitarget(boss, AiTarget) ->
    fetch_boss(AiTarget);
select_target_by_aitarget(BestTarget, AiTarget) ->
    case split(BestTarget) of
        {MinOrMax, Term} ->
            target_by(AiTarget, MinOrMax, Term, 1);
        _ ->
            [util:rand_list(AiTarget)]
    end.

%% 判断对面有没有嘲讽盾
enemy_has_taunt_shield(APos) ->
    lists:filter(fun combat_buff:has_taunt_shield/1, all_enemy(APos)).

%% @doc 根据技能表的优先目标，选目标
select_target_by_besttarget(Pos, alive_enemy, boss, EffTargetType, TargetNum) ->
    case fetch_boss() of
        [] ->
            select_effect_targets_(Pos, 0, EffTargetType, TargetNum);
        BossPos ->
            BossPos
    end;
select_target_by_besttarget(Pos, alive_enemy, has_reduce_def, EffTargetType, TargetNum) ->
    %% 优先破甲
    EnemyObjects = all_alive_enemy_object(Pos),
    EnemyObjects2 = [E || E <- EnemyObjects, combat_buff:has_hidden(E) =:= false],
    R = case fetch_by_buff_group(EnemyObjects2, ?REDUCE_DEF_BUFF_GROUP) of
        [] ->
            select_effect_targets_(Pos, 0, EffTargetType, TargetNum);
        TargetPos ->
            TargetPos
    end,
    case R of
        [] ->
            case fetch_by_buff_group(EnemyObjects, ?REDUCE_DEF_BUFF_GROUP) of
                [] ->
                    select_effect_targets_(Pos, 0, EffTargetType, TargetNum);
                TargetPos2 ->
                    TargetPos2
            end;
        _ -> R
    end;
select_target_by_besttarget(Pos, alive_enemy, career_type1, _EffTargetType, TargetNum) ->
    %% 优先英雄职业
    career_target_by(Pos, career_type1, TargetNum);
select_target_by_besttarget(Pos, alive_enemy, career_type2, _EffTargetType, TargetNum) ->
    career_target_by(Pos, career_type2, TargetNum);
select_target_by_besttarget(Pos, alive_enemy, career_type3, _EffTargetType, TargetNum) ->
    career_target_by(Pos, career_type3, TargetNum);
select_target_by_besttarget(Pos, alive_enemy, career_type4, _EffTargetType, TargetNum) ->
    career_target_by(Pos, career_type4, TargetNum);


select_target_by_besttarget(Pos, alive_enemy, BestTarget, EffTargetType, TargetNum) ->
    case split(BestTarget) of
        {MinOrMax, Term} ->
            enemy_target_by(Pos, MinOrMax, Term, TargetNum);
        _ ->
            select_effect_targets_(Pos, 0, EffTargetType, TargetNum)
    end;
select_target_by_besttarget(Pos, alive_ally, BestTarget, EffTargetType, TargetNum) ->
    case split(BestTarget) of
        {MinOrMax, Term} ->
            ally_target_by(Pos, MinOrMax, Term, [], TargetNum);
        _ ->
            select_effect_targets_(Pos, 0, EffTargetType, TargetNum)
    end;
select_target_by_besttarget(Pos, dead_ally, _, _EffTargetType, TargetNum) ->
    select_effect_targets_(Pos, 0, dead_ally, TargetNum);
select_target_by_besttarget(Pos, self, _, _EffTargetType, TargetNum) ->
    select_effect_targets_(Pos, 0, self, TargetNum);
select_target_by_besttarget(Pos, alive_except_self, _BestTarget, _EffTargetType, TargetNum) ->
    select_effect_targets_(Pos, 0, alive_except_self, TargetNum);
select_target_by_besttarget(Pos, alive_ally_except_self, BestTarget, _EffTargetType, TargetNum) ->
    case split(BestTarget) of
        {MinOrMax, Term} ->
            ally_target_by(Pos, MinOrMax, Term, [Pos], TargetNum);
        _ ->
            select_effect_targets_(Pos, 0, ally_except_self, TargetNum) 
    end;
select_target_by_besttarget(Pos, TargetType, BestTarget, EffTargetType, TargetNum) ->
    ?ERR("select skill target_ error ~w,~w,~w,~w,~w",[Pos, TargetType, BestTarget, EffTargetType, TargetNum]),
    [].

split(min_hp_per) -> {min, hp_per};
split(max_hp_per) -> {max, hp_per};
split(min_speed) -> {min, speed};
split(max_speed) -> {max, speed};
split(min_atk) -> {min, atk};
split(max_atk) -> {max, atk};
split(min_def_p) -> {min, def_p};
split(max_def_p) -> {max, def_p};
split(min_def_s) -> {min, def_s};
split(max_def_s) -> {max, def_s};
split(min_def) -> {min, def};
split(max_def) -> {max, def};
split(min_distance) -> {min, distance};
split(max_distance) -> {max, distance};
split(_) -> undefined.



%% @doc 根据英雄的职业选择目标
career_target_by(Pos, CareerType, TargetNum) ->
    career_target_by_(all_enemy(Pos), career_target_get_career(CareerType), TargetNum).
career_target_by_(AllPos, CareerType, TargetNum) ->
    Objects = [combat_dict:object(E) || E <- AllPos, combat_buff:has_hidden(combat_dict:object(E)) =:= false],
    AlivePos = [E || #fight_object{pos = E, hp = Hp, career = Career} <- Objects, Hp > 0 andalso Career == CareerType],
    AliveEnemyPos = [E || #fight_object{pos = E, hp = Hp} <- Objects, Hp > 0 andalso lists:member(E, AlivePos) == false],
    R = case length(AlivePos) >= TargetNum of
        true ->
            lists:sublist(AlivePos, TargetNum);
        _ ->
            AlivePos ++  list_util:rand_more(AliveEnemyPos, TargetNum - length(AlivePos))
    end,
    case R of
        [] ->
            career_target_by_2(AllPos, CareerType, TargetNum);
        _ ->
            R
    end.

career_target_by_2(AllPos, CareerType, TargetNum) ->
    Objects = [combat_dict:object(E) || E <- AllPos],
    AlivePos = [E || #fight_object{pos = E, hp = Hp, career = Career} <- Objects, Hp > 0 andalso Career == CareerType],
    AliveEnemyPos = [E || #fight_object{pos = E, hp = Hp} <- Objects, Hp > 0 andalso lists:member(E, AlivePos) == false],
    case length(AlivePos) >= TargetNum of
        true ->
            lists:sublist(AlivePos, TargetNum);
        _ ->
            AlivePos ++  list_util:rand_more(AliveEnemyPos, TargetNum - length(AlivePos))
    end.

career_target_get_career(career_type1) -> 4;
career_target_get_career(career_type2) -> 3;
career_target_get_career(career_type3) -> 2;
career_target_get_career(career_type4) -> 5;
career_target_get_career(_CareerType) ->
    ?ERR("=错误的优先职业目标配置数据：~w", [_CareerType]),
    0.

%% @doc 根据属性的最大最小值选取目标

enemy_target_by(Pos, MinOrMax, Attr, TargetNum) ->
    target_by(all_enemy(Pos), MinOrMax, Attr, TargetNum).

ally_target_by(Pos, min, distance, ExcludeList, TargetNum) ->
    target_by(lists:delete(Pos, all_ally(Pos)) -- ExcludeList, min, distance, TargetNum);
ally_target_by(Pos, MinOrMax, Attr, ExludeList, TargetNum) ->
    target_by(all_ally(Pos) -- ExludeList, MinOrMax, Attr, TargetNum).



target_by(AllPos, MinOrMax, hp_per, TargetNum) ->
    Objects = [combat_dict:object(E) || E <- AllPos, combat_buff:has_hidden(combat_dict:object(E)) =:= false],
    AlivePos = [{E, combat_effect:hp_per(FO)} || FO = #fight_object{pos = E, hp = Hp} <- Objects, Hp > 0],
    R = select_min_or_max(AlivePos, MinOrMax, TargetNum),
    case R of
        [] ->
            Objects0 = [combat_dict:object(E) || E <- AllPos],
            AlivePos0 = [{E, combat_effect:hp_per(FO)} || FO = #fight_object{pos = E, hp = Hp} <- Objects0, Hp > 0],
            select_min_or_max(AlivePos0, MinOrMax, TargetNum);
        _ -> R
    end;
target_by(AllPos, MinOrMax, distance, TargetNum) ->
    Objects = [combat_dict:object(E) || E <- AllPos, combat_buff:has_hidden(combat_dict:object(E)) =:= false],
    AlivePos = [{E, Distance} || #fight_object{pos = E, hp = Hp, distance = Distance} <- Objects, Hp > 0],
    R = select_min_or_max(AlivePos, MinOrMax, TargetNum),
    case R of
        [] ->
            Objects0 = [combat_dict:object(E) || E <- AllPos],
            AlivePos0 = [{E, Distance} || #fight_object{pos = E, hp = Hp, distance = Distance} <- Objects0, Hp > 0],
            select_min_or_max(AlivePos0, MinOrMax, TargetNum);
        _ -> R
    end;
target_by(AllPos, MinOrMax, Attr, TargetNum) ->
    Objects = [combat_dict:object(E) || E <- AllPos, combat_buff:has_hidden(combat_dict:object(E)) =:= false],
    AlivePos = [{E, attr_data:get_attr_val(FightAttr, Attr)} || #fight_object{pos = E, hp = Hp, fight_attr = FightAttr} <- Objects, Hp > 0],
    R = select_min_or_max(AlivePos, MinOrMax, TargetNum),
    case R of
        [] ->
            Objects0 = [combat_dict:object(E) || E <- AllPos],
            AlivePos0 = [{E, attr_data:get_attr_val(FightAttr, Attr)} || #fight_object{pos = E, hp = Hp, fight_attr = FightAttr} <- Objects0, Hp > 0],
            select_min_or_max(AlivePos0, MinOrMax, TargetNum);
        _ -> R
    end.

select_min_or_max([], _, _TargetNum) -> [];
select_min_or_max(SelectTarget, min, TargetNum) ->
    L1 = lists:keysort(2, SelectTarget),
    L2 = lists:sublist(L1, TargetNum),
    [EPos || {EPos, _} <- L2];
select_min_or_max(SelectTarget, max, TargetNum) ->
    L1 = lists:reverse(lists:keysort(2, SelectTarget)),
    L2 = lists:sublist(L1, TargetNum),
    [EPos || {EPos, _} <- L2].

%% @doc 在自己以外的目标里面选取一个boss
%% boss 只会在b那边
fetch_boss() ->
    fetch_boss(combat_dict:all_b()).

fetch_boss(PosList) ->
    Objects = [combat_dict:object(P) || P <- PosList],
    case [P || #fight_object{pos = P, hp = Hp, is_boss = true} <- Objects, Hp > 0, combat_buff:has_hidden(Objects) =:= false] of
        [] ->
            case [P || #fight_object{pos = P, hp = Hp, is_boss = true} <- Objects, Hp > 0] of
                [] ->
                    [];
                Bosses ->
                    [util:rand_list(Bosses)]
            end;
        Bosses ->
            [util:rand_list(Bosses)]
    end.


fetch_by_buff_group(EnemyObjects, ?REDUCE_DEF_BUFF_GROUP) ->
    FilterPos = lists:filtermap(fun(FO) ->
        case combat_buff:has_buff_by_group(FO, ?REDUCE_DEF_BUFF_GROUP) of
            true -> {true, FO#fight_object.pos};
            false -> false
        end end, EnemyObjects),
    case FilterPos of
        [] -> [];
        _ -> [util:rand_list(FilterPos)]
    end.

select_targets_(Actor, _Target, SkillId, skill, TargetNum) ->
    #skill_data{target = TargetType, best_target = BestTarget} = skill_data:get_skill(SkillId),
    select_target_by_besttarget(Actor, TargetType, BestTarget, skill, TargetNum);
select_targets_(Actor, Target, _SkillId, TargetType, TargetNum) ->
    select_effect_targets_(Actor, Target, TargetType, TargetNum).
select_effect_targets_(Actor, 0, TargetType, TargetNum) ->
    do_select_effect_targets(Actor, TargetType, TargetNum, get_enemy_of_hidden(Actor, TargetType));
select_effect_targets_(_Actor, Target, attack, _TargetNum) ->
    [Target];
select_effect_targets_(Actor, Target, TargetType, TargetNum) ->
    EnemyOfHidden = get_enemy_of_hidden(Actor, TargetType),
    EnemyObject = all_alive_enemy_object(Actor),
    Res =
        case lists:member(Target, EnemyOfHidden) of
            true ->
                do_select_effect_targets(Actor, TargetType, TargetNum, EnemyOfHidden);
            false ->
                TargetValid = is_target_valid(Actor, Target, TargetType),
                case TargetValid of
                    true ->
                        case lists:keyfind(Target, #fight_object.pos, EnemyObject) of
                            #fight_object{} = FO ->
                                case combat_buff:has_hidden(FO) of
                                    ture ->
                                        do_select_effect_targets(Actor, TargetType, TargetNum, EnemyOfHidden);
                                    _ ->
                                        [Target | do_select_effect_targets(Actor, TargetType, TargetNum - 1, [Target | EnemyOfHidden])]
                                end;
                            _ -> do_select_effect_targets(Actor, TargetType, TargetNum, EnemyOfHidden)
                        end;
%%                    [Target | do_select_effect_targets(Actor, TargetType, TargetNum - 1, [Target | EnemyOfHidden])];
                    {true, NewTargetType} ->
                        case lists:keyfind(Target, #fight_object.pos, EnemyObject) of
                            #fight_object{} = FO ->
                                case combat_buff:has_hidden(FO) of
                                    ture ->
                                        do_select_effect_targets(Actor, NewTargetType, TargetNum, EnemyOfHidden);
                                    _ ->
                                        [Target | do_select_effect_targets(Actor, NewTargetType, TargetNum - 1, [Target | EnemyOfHidden])]
                                end;
                            _ -> do_select_effect_targets(Actor, NewTargetType, TargetNum, EnemyOfHidden)
                        end;
%%                    [Target | do_select_effect_targets(Actor, NewTargetType, TargetNum - 1, [Target | EnemyOfHidden])];
                    false ->
                        do_select_effect_targets(Actor, TargetType, TargetNum, EnemyOfHidden);
                    {false, stop} -> [];
                    {false, Except} ->
                        do_select_effect_targets(Actor, TargetType, TargetNum, Except ++ EnemyOfHidden)
                end
        end,
    Res.
%%    Res1 = Res -- EnemyOfHidden,
    %% enemy_back_row, enemy_face_col
%%    case lists:member(TargetType, []) of
%%        true ->
%%            ALL = all_alive_enemy(Actor),
%%            HiddenS = [EnemyPos || FO = #fight_object{pos = EnemyPos} <- EnemyObject, combat_buff:has_hidden(FO)],
%%            R = util:rand_list_n(all_alive_enemy(Actor) -- HiddenS, TargetNum),
%%            RR =
%%                case R of
%%                    undefined ->
%%                        case erlang:length(ALL) =:= 1 andalso HiddenS =/= [] of
%%                            true ->
%%                                util:rand_list_n(HiddenS, TargetNum);
%%                            _ -> []
%%                        end;
%%                    _ -> R
%%                end,
%%            RR;
%%        _ -> Res1
%%    end.

get_all_alive_enemy_e(Actor, Except) ->
    All = all_alive_enemy(Actor),
    lists:subtract(All, Except).
	
	
%% @doc 判断技能选中的目标是否合理

%% max_hp_per_enemy 血量比例最大的敌方
%% max_hp_per_ally 血量比例最大的友方
%% 1. enemy_and_random  活着的敌方(指定目标 + 其他随机)
%% 2. ally_and_random  活着的己方(指定目标 + 其他随机)
%% 3. last_target  上次效果的目标
%% 4. self 自己
%% 5. enemy_to_die  打同一个目标打到死为止，目标死亡后才切换目标，死亡前不切换， 这个目标数量只能是1
%% 6. all_random 所有活着的单位随机
%% 7. ally_minimal_hp   %% 友方血量最少的
%% 8. enemy_minimal_hp   %% 敌方血量最少的
%% 9. switch_enemy    %% 切换敌方目标 同个技能的所有效果目标不同
%% 10. enemy_of_skill_target  %% 技能选中敌方目标，如果技能选中目标死亡，则不继续了
%% 11. targets_be_crit %% 被暴击的单位
%% 12. dead_ally %% 死亡的友方
%% 13. alive_except_self  除了自己活着的其他人
%% 14. ally_except_self 除了自己活着的友方
%% 15. min_hp_except_self_in_last除了自己的血量最少的受击目标
%% 16. enemy_except_skill_target  除了选中的敌方


-spec is_target_valid(integer(), integer(), TargetType::atom()) -> false | true | {true, NewTargetType::atom()} | {false, stop}.

is_target_valid(Actor, Target, enemy_default) ->
    (not combat_util:is_dead(Target)) andalso is_enemy(Actor, Target);
is_target_valid(Actor, Target, enemy_default_by_revanche_buff) -> %% %% 复仇选目标 默认敌方 如果有嘲讽 则按默认目标
    case combat_buff:has_taunt(combat_dict:object(Actor)) of
        {true, _} ->
            (not combat_util:is_dead(Target)) andalso is_enemy(Actor, Target);
        _ ->
            is_target_valid(Actor, Target, enemy_default)
    end;
is_target_valid(Actor, Target, enemy_and_random) ->
    (not combat_util:is_dead(Target)) andalso is_enemy(Actor, Target);
is_target_valid(Actor, Target, ally_and_random) ->
    (not combat_util:is_dead(Target)) andalso is_ally(Actor, Target);
is_target_valid(Actor, Actor, ally_except_self) -> false;
is_target_valid(Actor, Target, ally_except_self) ->
    (not combat_util:is_dead(Target)) andalso is_ally(Actor, Target);
is_target_valid(_Actor, Target, all_random) ->
    (not combat_util:is_dead(Target));
is_target_valid(Actor, Target, enemy_to_die) ->
    (not combat_util:is_dead(Target)) andalso is_enemy(Actor, Target);
is_target_valid(Actor, Target, enemy_of_skill_target) ->
    R = (not combat_util:is_dead(Target)) andalso is_enemy(Actor, Target),
    case R of
        false -> {false, stop};
        true -> {true, enemy_and_random_random}
    end;
is_target_valid(Actor, Target, dead_ally) ->
    combat_util:is_dead(Target) andalso is_ally(Actor, Target)
        andalso (not combat_buff:has_forbidden_revive(Target));
is_target_valid(Actor, Target, alive_except_self) ->
    Actor =/= Target andalso (not combat_util:is_dead(Target));
is_target_valid(Actor, Target, enemy_except_skill_target) ->
    case is_enemy(Actor, Target) of
        true -> {false, [Target]};
        false -> false
    end;
is_target_valid(_Actor, _Target, enemy_except_ago_effect_target) ->
    {false, combat_dict:get_ago_effect_target()};
is_target_valid(_Actor, _Target, _TargetType) ->
    %% 不需要指定的 target
    false.

%% 有洞察buff，不用判断对面有没有隐身buff
%% 没有洞察buff，目标不能为隐身的地方
get_enemy_of_hidden(Actor, TargetType) ->
    Object = combat_dict:object(Actor),
    case combat_buff:has_insight(Object) orelse
        lists:member(TargetType,
        [enemy_and_random, enemy_norepeat_target, last_target, last_hurt_target, last_target_select_num,enemy_except_ago_effect_target,enemy_minimal_hp_by_revanche_buff]) of
        true -> [];
        false ->
            case lists:member(TargetType,
                    [enemy_and_random, enemy_norepeat_target,last_target,last_hurt_target,last_target_select_num,enemy_except_ago_effect_target,enemy_minimal_hp_by_revanche_buff]) of
                false ->
                    EnemyObject = all_alive_enemy_object(Actor),
                    case erlang:length(EnemyObject) of
                        1 -> [];
                        _ ->
                            [EnemyPos || FO = #fight_object{pos = EnemyPos} <- EnemyObject, combat_buff:has_hidden(FO)]
                    end;
                _ -> []
            end
    end.

%% 后 中 前        前 中 后
%% 9  6  3         3  6  9
%% 8  5  2         2  5  8
%% 7  4  1         1  4  7
do_select_effect_targets(_Actor, _TargetType, TargetNum, _Except) when TargetNum =< 0 ->
    [];
do_select_effect_targets(Actor, enemy_and_random, TargetNum, Except) ->
    random_select(all_alive_enemy(Actor) -- Except, TargetNum);
do_select_effect_targets(Actor, enemy_and_random_by_revanche_buff, TargetNum, Except) -> %% 复仇选目标 随机X个
    AllList = all_alive_enemy(Actor),
    case get(arge_for_target_by_revanche) of
        BuffGroup when is_integer(BuffGroup) ->
            case [Pos || Pos <- AllList, combat_buff:has_buff_by_group(Pos, BuffGroup)] of
                [] ->
                    do_select_effect_targets(Actor, enemy_and_random_random, TargetNum, Except);
                PosLists ->
                    HpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}|| Pos <- PosLists],
                    OtherHpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}||Pos <- AllList -- PosLists],
                    ListSort = list_util:mkeysort2([{s, 2}, {s, 3}], HpList)  ++ list_util:shuffle(OtherHpList),
                    {L1, _} = list_util:split(TargetNum, ListSort),
                    [PosT || {PosT, _, _} <- L1]
            end;
        _ ->
            do_select_effect_targets(Actor, enemy_and_random_random, TargetNum, Except)
    end;
do_select_effect_targets(Actor, ally_and_random, TargetNum, Except) ->
    random_select(all_alive_ally(Actor) -- Except, TargetNum);
do_select_effect_targets(Actor, ally_random, TargetNum, Except) ->
    random_select(all_alive_ally(Actor) -- Except, TargetNum);
do_select_effect_targets(Actor, ally_except_self, TargetNum, Except) ->
    random_select(all_alive_ally(Actor) -- [Actor | Except], TargetNum);
do_select_effect_targets(_Actor, all_random, TargetNum, Except) ->
    random_select(all_alive() -- Except, TargetNum);	
do_select_effect_targets(_Actor, last_hurt_target, _N, Except) ->
    combat_dict:get_last_hurt_targets() -- Except;
do_select_effect_targets(_Actor, acc_hurt_target, _N, _Except) ->
    [Pos || Pos <- combat_dict:get_acc_hurt_targets(), not combat_util:is_dead(Pos)];
do_select_effect_targets(_Actor, acc_once_hurt_target, _N, _Except) ->
    [Pos || Pos <- combat_dict:get_acc_once_hurt_target(), not combat_util:is_dead(Pos)];
do_select_effect_targets(_Actor, last_target, _N, _Except) ->
    combat_dict:pop_last_targets();
do_select_effect_targets(_Actor, last_target_select_num, N, _Except) ->
    random_select(combat_dict:pop_last_targets() -- _Except, N);
do_select_effect_targets(Actor, min_hp_except_self_in_last, _N, _Except) ->
    %%
    Targets = combat_dict:get_last_targets() -- [Actor],
    AllyTargets = [TPos || TPos <- Targets, is_ally(Actor, TPos)],
    min_hp(AllyTargets);
do_select_effect_targets(Actor, self, _N, _Except) ->
    [Actor];
do_select_effect_targets(Actor, enemy_to_die, _TargetNum, _Except) ->
    select_for_e_to_d(Actor);
do_select_effect_targets(Actor, max_atk_ally, TargetNum, _Except) ->
    max_atk_ally(Actor, TargetNum);
do_select_effect_targets(Actor, max_hp_per_ally, TargetNum, _Except) ->
    max_hp_ally(Actor, TargetNum);
do_select_effect_targets(Actor, ally_minimal_hp, TargetNum, _Except) ->
    minimal_hp_ally(Actor, TargetNum);
do_select_effect_targets(Actor, ally_maximum_hp_max, TargetNum, _Except) ->
    max_hp_max_ally(Actor, TargetNum);
do_select_effect_targets(Actor, max_hp_per_enemy, _TargetNum, _Except) ->
    [max_hp_enemy(Actor)];
do_select_effect_targets(Actor, enemy_minimal_hp, TargetNum, _Except) ->
    minimal_hp_enemy(Actor, TargetNum);
do_select_effect_targets(Actor, enemy_minimal_hp_by_revanche_buff, TargetNum, Except) -> %% 复仇选目标 血量最低的目标
    AllList = get_all_alive_enemy_e(Actor, Except),
    case get(arge_for_target_by_revanche) of
        BuffGroup when is_integer(BuffGroup) ->
            case [Pos || Pos <- AllList, combat_buff:has_buff_by_group(Pos, BuffGroup)] of
                [] ->
                    do_select_effect_targets(Actor, enemy_minimal_hp, TargetNum, Except);
                PosLists ->
                    HpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}|| Pos <- PosLists],
                    OtherHpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}||Pos <- AllList -- PosLists],
                    ListSort = list_util:mkeysort2([{s, 2}, {s, 3}], HpList)  ++ list_util:mkeysort2([{s, 2}, {s, 3}], OtherHpList),
                    {L1, _} = list_util:split(TargetNum, ListSort),
                    [PosT || {PosT, _, _} <- L1]
            end;
        _ ->
            do_select_effect_targets(Actor, enemy_minimal_hp, TargetNum, Except)
    end;
do_select_effect_targets(Actor, switch_enemy, TargetNum, Except) ->
    LastTargets = skill_targets_be_selected(),
    do_select_effect_targets(Actor, enemy_and_random_random, TargetNum, Except ++ LastTargets);
do_select_effect_targets(_Actor, targets_be_crit, _TargetNum, _Except) ->
    combat_dict:targets_be_crit();
do_select_effect_targets(Actor, dead_ally, TargetNum, Except) ->
    PosL = all_dead_ally_can_revive(Actor) -- Except,
    PosL1 = [Pos || Pos <- PosL, not combat_buff:has_ghost(combat_dict:object(Pos))],
    case random_select(PosL, TargetNum) of 
        [] -> random_select(PosL, TargetNum);
        PL when length(PL) >= TargetNum -> PL;
        PL -> PL ++ random_select(PosL -- PosL1, TargetNum - length(PL))
    end;
do_select_effect_targets(Actor, alive_except_self, TargetNum, Except) ->
    random_select(lists:delete(Actor, all_alive()) -- Except, TargetNum);
do_select_effect_targets(Actor, enemy_except_skill_target, TargetNum, Except) ->
    random_select(get_all_alive_enemy_e(Actor, Except), TargetNum);
do_select_effect_targets(Actor, enemy_except_ago_effect_target, TargetNum, Except) ->
    random_select(get_all_alive_enemy_e(Actor, Except), TargetNum);
do_select_effect_targets(Actor, ally_negative_buff_target, TargetNum, _Except) ->
    L = all_ally_negative_buff(Actor),
    case random_select(L, TargetNum) of 
        [] -> random_select(all_alive_ally(Actor), TargetNum);
        PosL when length(PosL) >= TargetNum -> PosL;
        PosL -> PosL ++ random_select(all_alive_ally(Actor) -- L, TargetNum - length(PosL))
    end;
do_select_effect_targets(Actor, enemy_firing_target, TargetNum, Except) ->
    L = all_enemy_firing(Actor),
    case random_select(L, TargetNum) of 
        [] -> random_select(get_all_alive_enemy_e(Actor, Except), TargetNum);
        PosL when length(PosL) >= TargetNum -> PosL;
        PosL -> PosL ++ random_select(get_all_alive_enemy_e(Actor, Except) -- L, TargetNum - length(PosL))
    end;
do_select_effect_targets(Actor, enemy_norepeat_target, TargetNum, Except) ->
    UsedTargets = combat_dict:get_skill_target(),
    EnemyList = [Pos || Pos <- get_all_alive_enemy_e(Actor, Except), not lists:member(Pos, UsedTargets)],
    random_select(EnemyList, TargetNum);
do_select_effect_targets(Actor, enemy_default, TargetNum, Except) -> %% 默认敌方
    PosList = case col_no(Actor) of
        1 -> [[[1],[3],[2],[4],[6],[5],[7],[9],[8]]];
        2 -> [[[2],[3],[1],[5],[6],[4],[8],[9],[7]]];
        3 -> [[[3],[2],[1],[6],[5],[4],[9],[8],[7]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 1, []);
	
do_select_effect_targets(Actor, enemy_and_random_random, TargetNum, Except) -> %% 敌方随机
    random_select(get_all_alive_enemy_e(Actor, Except), TargetNum);  
	
	
do_select_effect_targets(Actor, enemy_default_by_revanche_buff, TargetNum, Except) -> %% %% 复仇选目标 默认敌方
    AllList = get_all_alive_enemy_e(Actor, Except),
    case get(arge_for_target_by_revanche) of
        BuffGroup when is_integer(BuffGroup) ->
            case [Pos || Pos <- AllList, combat_buff:has_buff_by_group(Pos, BuffGroup)] of
                [] ->
                    do_select_effect_targets(Actor, enemy_default, TargetNum, Except);
                PosLists ->
                    HpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}|| Pos <- PosLists],
                    ListSort = list_util:mkeysort2([{s, 2}, {s, 3}], HpList),
                    {L1, _} = list_util:split(TargetNum, ListSort),
                    [PosT || {PosT, _, _} <- L1]
            end;
        _ ->
            do_select_effect_targets(Actor, enemy_default, TargetNum, Except)
    end;
do_select_effect_targets(Actor, enemy_front_row, TargetNum, Except) -> %% 优先打前排目标，最优先自己对面的，对面没有随机打两边的，前排没有则打中排，中排没有打后排
    PosList = case col_no(Actor) of
        1 -> [[[1],[2,3]],[[4],[5,6]],[[7],[8,9]]];
        2 -> [[[2],[1,3]],[[5],[4,6]],[[8],[7,9]]];
        3 -> [[[3],[1,2]],[[6],[4,5]],[[9],[7,8]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 1, []);
do_select_effect_targets(Actor, enemy_middle_row, TargetNum, Except) -> %% 优先中排对面，没有打中排两边，再次前排，最后后排
    PosList = case col_no(Actor) of
        1 -> [[[4],[5,6]],[[1],[2,3]],[[7],[8,9]]];
        2 -> [[[5],[4,6]],[[2],[1,3]],[[8],[7,9]]];
        3 -> [[[6],[4,5]],[[3],[1,2]],[[9],[7,8]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 1, []);
do_select_effect_targets(Actor, enemy_back_row, TargetNum, Except) -> %% 优先后排，其次前排、中排
    PosList = case col_no(Actor) of
        1 -> [[[7],[8,9]],[[4],[5,6]],[[1],[2,3]]];
        2 -> [[[8],[7,9]],[[5],[4,6]],[[2],[1,3]]];
        3 -> [[[9],[7,8]],[[6],[4,5]],[[3],[1,2]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 1, []);
do_select_effect_targets(Actor, enemy_face_col, TargetNum, Except) -> %% 优先打对面一行，如果没有目标，则打最上面的1行，其次中间行，再次最下行
    PosList = case col_no(Actor) of
        1 -> [[[1,4,7]],[[3,6,9]],[[2,5,8]]];
        2 -> [[[2,5,8]],[[3,6,9]],[[1,4,7]]];
        3 -> [[[3,6,9]],[[2,5,8]],[[1,4,7]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 1, []);
do_select_effect_targets(Actor, enemy_face_col_max_num, TargetNum, Except) -> %% 优先打对面人数最多的一行
    Pos1 = inc_random_select([[[1,4,7]]], get_all_alive_enemy_e(Actor, Except), TargetNum, 2, []),
    Pos2 = inc_random_select([[[3,6,9]]], get_all_alive_enemy_e(Actor, Except), TargetNum, 2, []),
    Pos3 = inc_random_select([[[2,5,8]]], get_all_alive_enemy_e(Actor, Except), TargetNum, 2, []),
    ACol = col_no(Actor),
    PosT1 = util:if_true(ACol == 1, Pos1, util:if_true(ACol == 2, Pos3, Pos2)),
    PosT2 = util:if_true(length(Pos1) > length(PosT1), Pos1, PosT1),
    PosT3 = util:if_true(length(Pos2) > length(PosT2), Pos2, PosT2),
    util:if_true(length(Pos3) > length(PosT3), Pos3, PosT3);
do_select_effect_targets(Actor, enemy_1_2_row, TargetNum, Except) -> %% 优先打前中排目标，没有打后排
    AllPos = get_all_alive_enemy_e(Actor, Except),
    case inc_random_select([[[1,2,3]]], AllPos, TargetNum, 2, []) of
        [] -> inc_random_select([[[4,5,6]],[[7,8,9]]], AllPos, TargetNum, 2, []);
        Pos1 -> inc_random_select([[[4,5,6]]], AllPos, TargetNum - length(Pos1), 2, Pos1)
    end;
do_select_effect_targets(Actor, enemy_front_row_acc, TargetNum, Except) -> %% 优先打前排目标，最优先自己对面的，对面没有随机打两边的，前排没有则打中排，中排没有打后排  人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[1],[2,3],[4],[5,6],[7],[8,9]]];
        2 -> [[[2],[1,3],[5],[4,6],[8],[7,9]]];
        3 -> [[[3],[1,2],[6],[4,5],[9],[7,8]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_middle_row_acc, TargetNum, Except) -> %% 优先中排对面，没有打中排两边，再次前排，最后后排   人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[4],[5,6],[1],[2,3],[7],[8,9]]];
        2 -> [[[5],[4,6],[2],[1,3],[8],[7,9]]];
        3 -> [[[6],[4,5],[3],[1,2],[9],[7,8]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_back_row_acc, TargetNum, Except) -> %% 优先后排，其次前排、中排   人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[7],[8,9],[4],[5,6],[1],[2,3]]];
        2 -> [[[8],[7,9],[5],[4,6],[2],[1,3]]];
        3 -> [[[9],[7,8],[6],[4,5],[3],[1,2]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_face_col_acc, TargetNum, Except) -> %% 优先打对面一行，如果没有目标，则打最上面的1行，其次中间行，再次最下行  人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[1,4,7],[3,6,9],[2,5,8]]];
        2 -> [[[2,5,8],[3,6,9],[1,4,7]]];
        3 -> [[[3,6,9],[2,5,8],[1,4,7]]]
    end,
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_1_2_row_acc, TargetNum, Except) -> %% 优先打前中排目标，没有打后排   人数补足处理
    PosList = [[[1,2,3],[4,5,6],[7,8,9]]],
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_2_3_row_acc, TargetNum, Except) -> %% 优先打中后排目标，没有打前排排   人数补足处理
    PosList = [[[4,5,6,7,8,9], [1,2,3]]],
    inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_2_3_row_acc_by_revanche_buff, TargetNum, Except) -> %% 复仇选目标 优先打中后排
    AllList = all_alive_enemy(Actor),
    case get(arge_for_target_by_revanche) of
        BuffGroup when is_integer(BuffGroup) ->
            case [Pos || Pos <- AllList, combat_buff:has_buff_by_group(Pos, BuffGroup)] of
                [] ->
                    do_select_effect_targets(Actor, enemy_2_3_row_acc, TargetNum, Except);
                PosLists ->
                    HpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}|| Pos <- PosLists],
                    ListSort = list_util:mkeysort2([{s, 2}, {s, 3}], HpList),
                    {L1, _} = list_util:split(TargetNum, ListSort),
                    RevanchePos = [PosT || {PosT, _, _} <- L1],
                    Num = length(RevanchePos),
                    ?DEBUG("复仇选目标 优先打中后排:~w", [{HpList, ListSort, L1, RevanchePos}]),
                    case Num >= TargetNum of
                        true ->
                            RevanchePos;
                        _ ->
                            PosList = [[[4,5,6,7,8,9], [1,2,3]]],
                            OtherPos = inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except) -- RevanchePos, TargetNum - Num, 9, []),
                            ?DEBUG("复仇选目标 优先打中后排:~w", [{HpList, ListSort, L1, RevanchePos, PosList, OtherPos}]),
                            RevanchePos ++ OtherPos
                    end
            end;
        _ ->
            do_select_effect_targets(Actor, enemy_2_3_row_acc, TargetNum, Except)
    end;
do_select_effect_targets(Actor, enemy_2_3_row_acc_with_atk, TargetNum, _Except) -> %% 攻击高低排序优先打中后排目标，没有打前排排   人数补足处理
    PosList = [[[4,5,6,7,8,9], [1,2,3]]],
    inc_random_select2(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_back_row_acc_with_atk, TargetNum, _Except) -> %% 攻击高低排序优先打后排目标，没有打前排排   人数补足处理
    PosList = [[[7,8,9], [4,5,6], [1,2,3]]],
    inc_random_select2(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_back_row_acc_with_hp_per, TargetNum, _Except) -> %% 血量高低排序优先打后排目标，没有打前排排   人数补足处理
    PosList = [[[7,8,9], [4,5,6], [1,2,3]]],
    inc_random_select_with_hp_per(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_back_row_acc_with_hp_per_exit_self, TargetNum, _Except) -> %% 血量高低排序优先打后排目标，没有打前排排   人数补足处理
    PosList = [[[7,8,9], [4,5,6], [1,2,3]]],
    inc_random_select_with_hp_per(PosList, other_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, enemy_back_row_acc_with_no_immune, TargetNum, Except) -> %% 优先无免疫打后排目标，没有打前中排   人数补足处理
    PosList = [[[7,8,9], [4,5,6], [1,2,3]]],
    case inc_random_select_with_no_immune(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, []) of
        L = [_ | _] -> L;
        _ ->
            inc_random_select(PosList, get_all_alive_enemy_e(Actor, Except), TargetNum, 9, [])
    end;
do_select_effect_targets(Actor, ally_front_row, TargetNum, _Except) -> %% 优先已方前排目标，最优先自己对面的，对面没有随机打两边的，前排没有则打中排，中排没有打后排
    PosList = case col_no(Actor) of
        1 -> [[[1],[2,3]],[[4],[5,6]],[[7],[8,9]]];
        2 -> [[[2],[1,3]],[[5],[4,6]],[[8],[7,9]]];
        3 -> [[[3],[1,2]],[[6],[4,5]],[[9],[7,8]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 1, []);
do_select_effect_targets(Actor, ally_middle_row, TargetNum, _Except) -> %% 优先已方中排对面，没有打中排两边，再次前排，最后后排
    PosList = case col_no(Actor) of
        1 -> [[[4],[5,6]],[[1],[2,3]],[[7],[8,9]]];
        2 -> [[[5],[4,6]],[[2],[1,3]],[[8],[7,9]]];
        3 -> [[[6],[4,5]],[[3],[1,2]],[[9],[7,8]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 1, []);
do_select_effect_targets(Actor, ally_back_row, TargetNum, _Except) -> %% 优先已方后排，其次前排、中排
    PosList = case col_no(Actor) of
        1 -> [[[7],[8,9]],[[4],[5,6]],[[1],[2,3]]];
        2 -> [[[8],[7,9]],[[5],[4,6]],[[2],[1,3]]];
        3 -> [[[9],[7,8]],[[6],[4,5]],[[3],[1,2]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 1, []);
do_select_effect_targets(Actor, ally_face_col, TargetNum, _Except) -> %% 优先已方对面一行，如果没有目标，则打最上面的1行，其次中间行，再次最下行
    PosList = case col_no(Actor) of
        1 -> [[[1,4,7]],[[3,6,9]],[[2,5,8]]];
        2 -> [[[2,5,8]],[[3,6,9]],[[1,4,7]]];
        3 -> [[[3,6,9]],[[2,5,8]],[[1,4,7]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 1, []);
do_select_effect_targets(Actor, ally_1_2_row, TargetNum, _Except) -> %% 优先已方前中排目标，没有打后排
    AllPos = all_alive_ally(Actor),
    case inc_random_select([[[1,2,3]]], AllPos, TargetNum, 2, []) of 
        [] -> inc_random_select([[[4,5,6]],[[7,8,9]]], AllPos, TargetNum, 2, []);
        Pos1 -> inc_random_select([[[4,5,6]]], AllPos, TargetNum - length(Pos1), 2, Pos1)
    end;
do_select_effect_targets(Actor, ally_front_row_acc, TargetNum, _Except) -> %% 优先已方前排目标，最优先自己对面的，对面没有随机打两边的，前排没有则打中排，中排没有打后排  人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[1],[2,3],[4],[5,6],[7],[8,9]]];
        2 -> [[[2],[1,3],[5],[4,6],[8],[7,9]]];
        3 -> [[[3],[1,2],[6],[4,5],[9],[7,8]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, ally_middle_row_acc, TargetNum, _Except) -> %% 优先已方中排对面，没有打中排两边，再次前排，最后后排   人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[4],[5,6],[1],[2,3],[7],[8,9]]];
        2 -> [[[5],[4,6],[2],[1,3],[8],[7,9]]];
        3 -> [[[6],[4,5],[3],[1,2],[9],[7,8]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, ally_back_row_acc, TargetNum, _Except) -> %% 优先已方后排，其次前排、中排   人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[7],[8,9],[4],[5,6],[1],[2,3]]];
        2 -> [[[8],[7,9],[5],[4,6],[2],[1,3]]];
        3 -> [[[9],[7,8],[6],[4,5],[3],[1,2]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, ally_face_col_acc, TargetNum, _Except) -> %% 优先已方对面一行，如果没有目标，则打最上面的1行，其次中间行，再次最下行  人数补足处理
    PosList = case col_no(Actor) of
        1 -> [[[1,4,7],[3,6,9],[2,5,8]]];
        2 -> [[[2,5,8],[3,6,9],[1,4,7]]];
        3 -> [[[3,6,9],[2,5,8],[1,4,7]]]
    end,
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, ally_1_2_row_acc, TargetNum, _Except) -> %% 优先已方前中排目标，没有打后排   人数补足处理
    PosList = [[[1,2,3],[4,5,6],[7,8,9]]],
    inc_random_select(PosList, all_alive_ally(Actor), TargetNum, 9, []);
do_select_effect_targets(Actor, not_selected, TargetNum, Except) -> %% 优先还没选择过的
    AllPos = get_all_alive_enemy_e(Actor, Except),
    SkillId = combat_dict:get_now_skill_select(),
    SelectedPos = combat_dict:get_skill_selected(Actor, SkillId),
    NotSelectedPos = AllPos -- SelectedPos, 
    L1 = random_select(NotSelectedPos, TargetNum),
    case TargetNum - length(L1) of 
        N when N > 0 ->
            L2 = random_select(SelectedPos, N),
            combat_dict:set_skill_selected(Actor, SkillId, L2),
            L1 ++ L2;
        _ ->
            combat_dict:set_skill_selected(Actor, SkillId, L1 ++ SelectedPos),
            L1 
    end;
do_select_effect_targets(Actor, buff_can_fetch, TargetNum, _Except) -> %% 优先还没选择过的
    AllPos = all_alive_enemy(Actor),
    ?COMBAT_INFO("buff_can_fetch_target=~w", [Actor]),
    PosL1 = [Pos || Pos <- AllPos, combat_buff:has_fetch_buff(Pos)],
    L1 = random_select(PosL1, TargetNum),
    case max(0, TargetNum - length(L1)) of 
        0 -> L1;
        N -> L1 ++ random_select(AllPos -- PosL1, N) 
    end;
do_select_effect_targets(Actor, ally_buff_target, TargetNum, _Except) -> %% 优先控制和负面状态友方
    AllPos = all_alive_ally(Actor),
    PosList1 = [logic_pos(Pos) || Pos <- AllPos, combat_buff:has_control_buff(combat_dict:object(Pos))],
    PosList2 = [logic_pos(Pos) || Pos <- AllPos, not lists:member(logic_pos(Pos), PosList1), combat_buff:has_negative_buff(Pos)],
    PosList3 = [logic_pos(Pos) || Pos <- AllPos, not lists:member(logic_pos(Pos), PosList1), not lists:member(logic_pos(Pos), PosList2)],
    PosList = [[PosList1, PosList2, PosList3]],
    ?COMBAT_INFO("ally_buff_target == ~w", [PosList]),
    inc_random_select(PosList, AllPos, TargetNum, 9, []);
do_select_effect_targets(_Actor, _TargetType, _, _) ->
    ?COMBAT_INFO("target not deal ~w",[_TargetType]),
    [].

%% 累计随机选择
inc_random_select([],  _TargetList, _TargetNum, _IncNum, PosL) ->
    PosL;
inc_random_select(_,  _TargetList, _TargetNum, 0, PosL) ->
    PosL;
inc_random_select([I | T],  TargetList, TargetNum, IncNum, PosL) ->
    case inc_random_select_(I, TargetList, TargetNum, []) of 
        [] -> inc_random_select(T, TargetList, TargetNum, IncNum, PosL);
        PosL1 -> inc_random_select(T, TargetList, TargetNum - length(PosL1), IncNum - 1, PosL ++ PosL1)
    end.
inc_random_select_([], _TargetList, _TargetNum, PosL) ->
    PosL;
inc_random_select_([L | T], TargetList, TargetNum, PosL) ->
    case [Pos || Pos <- TargetList, lists:member(logic_pos(Pos), L)] of 
        [] -> inc_random_select_(T, TargetList, TargetNum, PosL);
        L1 when length(L1) >= TargetNum ->
            PosL ++ random_select(L1, TargetNum);
        L1 ->
            inc_random_select_(T, TargetList, TargetNum - length(L1), PosL ++ L1)
    end.

%% 累计随机选择
inc_random_select2([],  _TargetList, _TargetNum, _IncNum, PosL) ->
    PosL;
inc_random_select2(_,  _TargetList, _TargetNum, 0, PosL) ->
    PosL;
inc_random_select2([I | T],  TargetList, TargetNum, IncNum, PosL) ->
    case inc_random_select2_(I, TargetList, TargetNum, []) of
        [] -> inc_random_select2(T, TargetList, TargetNum, IncNum, PosL);
        PosL1 -> inc_random_select2(T, TargetList, TargetNum - length(PosL1), IncNum - 1, PosL ++ PosL1)
    end.
inc_random_select2_([], _TargetList, _TargetNum, PosL) ->
    PosL;
inc_random_select2_([L | T], TargetList, TargetNum, PosL) ->
    case [Pos || Pos <- TargetList, lists:member(logic_pos(Pos), L)] of
        [] -> inc_random_select2_(T, TargetList, TargetNum, PosL);
        L1 when length(L1) >= TargetNum ->
            PosL ++ random_select_with_atk(L1, TargetNum);
        L1 ->
            inc_random_select2_(T, TargetList, TargetNum - length(L1), PosL ++ L1)
    end.

%% 累计随机选择
inc_random_select_with_hp_per([],  _TargetList, _TargetNum, _IncNum, PosL) ->
    PosL;
inc_random_select_with_hp_per(_,  _TargetList, _TargetNum, 0, PosL) ->
    PosL;
inc_random_select_with_hp_per([I | T],  TargetList, TargetNum, IncNum, PosL) ->
    case inc_random_select2_with_hp_per_(I, TargetList, TargetNum, []) of
        [] -> inc_random_select_with_hp_per(T, TargetList, TargetNum, IncNum, PosL);
        PosL1 -> inc_random_select_with_hp_per(T, TargetList, TargetNum - length(PosL1), IncNum - 1, PosL ++ PosL1)
    end.
inc_random_select2_with_hp_per_([], _TargetList, _TargetNum, PosL) ->
    PosL;
inc_random_select2_with_hp_per_([L | T], TargetList, TargetNum, PosL) ->
    case [Pos || Pos <- TargetList, lists:member(logic_pos(Pos), L)] of
        [] -> inc_random_select2_with_hp_per_(T, TargetList, TargetNum, PosL);
        L1 when length(L1) >= TargetNum ->
            PosL ++ random_select_with_hp(L1, TargetNum);
        L1 ->
            inc_random_select2_with_hp_per_(T, TargetList, TargetNum - length(L1), PosL ++ L1)
    end.

%% 累计随机选择
inc_random_select_with_no_immune([],  _TargetList, _TargetNum, _IncNum, PosL) ->
    PosL;
inc_random_select_with_no_immune(_,  _TargetList, _TargetNum, 0, PosL) ->
    PosL;
inc_random_select_with_no_immune([I | T],  TargetList, TargetNum, IncNum, PosL) ->
    case inc_random_select_with_no_immune_(I, TargetList, TargetNum, []) of
        [] -> inc_random_select_with_no_immune(T, TargetList, TargetNum, IncNum, PosL);
        PosL1 -> inc_random_select_with_no_immune(T, TargetList, TargetNum - length(PosL1), IncNum - 1, PosL ++ PosL1)
    end.
inc_random_select_with_no_immune_([], _TargetList, _TargetNum, PosL) ->
    PosL;
inc_random_select_with_no_immune_([L | T], TargetList, TargetNum, PosL) ->
    case [Pos || Pos <- TargetList, lists:member(logic_pos(Pos), L) andalso (not combat_buff:check_immune(combat_dict:object(Pos), negative))] of
        [] -> inc_random_select_with_no_immune_(T, TargetList, TargetNum, PosL);
        L1 when length(L1) >= TargetNum ->
            PosL ++ random_select_with_no_immune(L1, TargetNum);
        L1 ->
            inc_random_select_with_no_immune_(T, TargetList, TargetNum - length(L1), PosL ++ L1)
    end.

all_enemy_firing(Actor) ->
    AllEnemy = all_alive_enemy(Actor),
    case [Pos || Pos <- AllEnemy, combat_buff:has_buff_by_group(Pos, 210)] of
        [] -> AllEnemy;
        PosL -> PosL 
    end.

all_ally_negative_buff(Actor) ->
    AllEnemy = all_alive_ally(Actor),
    case [Pos || Pos <- AllEnemy, combat_buff:has_negative_buff(Pos)] of
        [] -> AllEnemy;
        PosL -> PosL 
    end.

select_for_e_to_d(Actor) ->
    case combat_dict:pop_last_targets() of
        [Target] ->
            case combat_util:is_dead(Target) of
                true -> random_for_e_to_d(Actor);
                false -> [Target]
            end;
        _ -> random_for_e_to_d(Actor)
    end.

random_for_e_to_d(Actor) ->
    All = all_alive_enemy(Actor),
    random_select(All, 1).

-spec other_ally(Pos::integer()) -> [integer()].
other_ally(Pos) ->
    lists:delete(Pos, all_alive_ally(Pos)).

%% @doc 除自己外的其他人
other(Pos) ->
    lists:delete(Pos, all_alive()).

min_hp([]) -> [];
min_hp([Target]) -> [Target];
min_hp(Targets) ->
    List1 = [{Pos, Hp} || #fight_object{pos = Pos, hp = Hp} <- alive_object(Targets)],
    case lists:keysort(2, List1) of
        [] -> [];
        [{Pos, _} | _T] -> [Pos]
    end.

minimal_hp_ally(ActorPos, TargetNum) ->
    HpPerList = [{Pos, combat_effect:hp_per(FO), combat_effect:hp(FO)}|| FO = #fight_object{pos = Pos} <- alive_object(all_ally(ActorPos))],
%%    ListSort = lists:keysort(2, HpPerList),
    ListSort = util:keys_sort([3, {asc,2}], HpPerList),  %% 判断修改为优先百分比 然后血量值
    {L1, _} = list_util:split(TargetNum, ListSort),
    [TmpPos || {TmpPos, _, _} <- L1].

max_hp_ally(ActorPos, TargetNum) ->
    HpPerList = [{Pos, combat_effect:hp_per(Pos)}|| Pos <- all_ally(ActorPos)],
    ListSort = lists:keysort(2, HpPerList),
    {L1, _} = list_util:split(TargetNum, lists:reverse(ListSort)),
    [TmpPos || {TmpPos, _} <- L1].

max_atk_ally(ActorPos, TargetNum) ->
    HpPerList = [{Pos, combat_effect:attack(Pos)}|| Pos <- all_alive_ally(ActorPos)],
    ListSort = lists:keysort(2, HpPerList),
    {L1, _} = list_util:split(TargetNum, lists:reverse(ListSort)),
    [TmpPos || {TmpPos, _} <- L1].

max_hp_max_ally(Actor, TargetNum) ->
    HpMaxList = [{Pos, combat_effect:hp_max(Pos)}|| Pos <- all_ally(Actor)],
    ListSort = lists:keysort(2, HpMaxList),
    {L1, _} = list_util:split(TargetNum, lists:reverse(ListSort)),
    [TmpPos || {TmpPos, _} <- L1].


minimal_hp_enemy(ActorPos, TargetNum) ->
    HpPerList = [{Pos, combat_effect:hp_per(FO)}|| FO = #fight_object{pos = Pos} <- alive_object(all_enemy(ActorPos)), combat_buff:has_hidden(FO) =/= true],
    List = lists:keysort(2, HpPerList),
    {L, _} = list_util:split(TargetNum, List),
    R = [MaxPos || {MaxPos, _} <- L],
    case R of
        [] ->
            HpPerList0 = [{Pos, combat_effect:hp_per(FO)}|| FO = #fight_object{pos = Pos} <- alive_object(all_enemy(ActorPos))],
            List0 = lists:keysort(2, HpPerList0),
            {L0, _} = list_util:split(TargetNum, List0),
            [MaxPos0 || {MaxPos0, _} <- L0];
        _ -> R
    end.

max_hp_enemy(ActorPos) ->
    HpPerList = [{Pos, combat_effect:hp_per(Pos)}|| Pos <- all_enemy(ActorPos)],
    ListSort = lists:keysort(2, HpPerList),
    {MaxPos, _} = lists:last(ListSort),
    MaxPos.

%% 所有友方单位
all_ally_objects(Pos) ->
    [combat_dict:object(P) || P <- all_ally(Pos)].

ally_dead_num(Pos) ->
    Objects = [combat_dict:object(P) || P <- all_ally(Pos)],
    length([O || O = #fight_object{hp = Hp} <- Objects, Hp =< 0]).

all_dead_num() ->
    Objects = [combat_dict:object(P) || P <- combat_dict:all()],
    length([O || O = #fight_object{hp = Hp} <- Objects, Hp =< 0]).

all_ally(Pos) ->
    case is_a(Pos) of
        true -> combat_dict:all_a();
        false -> combat_dict:all_b()
    end.

is_enemy(APos, TPos) ->
    case is_a(APos) of
        true -> is_b(TPos);
        false -> is_a(TPos)
    end.

is_ally(APos, TPos) ->
    case is_a(APos) of
        true -> is_a(TPos);
        false -> is_b(TPos)
    end.



random_select([], _N) -> [];
random_select(_, N) when N < 1 -> [];
random_select(List, N) ->
    List1 = list_util:shuffle(List),
    {L1, _} = list_util:split(N, List1),
    L1.

random_select_with_atk([], _N) -> [];
random_select_with_atk(_, N) when N < 1 -> [];
random_select_with_atk(List, N) ->
    AtkList = [{Pos, combat_effect:attack(Pos)}|| Pos <- List],
    ListSort = lists:keysort(2, AtkList),
    {L1, _} = list_util:split(N, lists:reverse(ListSort)),
    [PosT || {PosT, _} <- L1].

random_select_with_hp([], _N) -> [];
random_select_with_hp(_, N) when N < 1 -> [];
random_select_with_hp(List, N) ->
    HpList = [{Pos, combat_effect:hp_per(Pos), combat_effect:hp(Pos)}|| Pos <- List],
    ListSort = list_util:mkeysort2([{s, 2}, {s, 3}], HpList),
    {L1, _} = list_util:split(N, ListSort),
    [PosT || {PosT, _, _} <- L1].

random_select_with_no_immune([], _N) -> [];
random_select_with_no_immune(_, N) when N < 1 -> [];
random_select_with_no_immune(List, N) ->
%%    HpList = [Pos|| Pos <- List, not combat_buff:has_immune(combat_dict:object(Pos))],
    HpList = [Pos|| Pos <- List, not combat_buff:check_immune(combat_dict:object(Pos), negative)],
    {L1, _} = list_util:split(N, list_util:shuffle(HpList)),
    L1.

all_alive() ->
    [combat_util:pos(O) || O <- combat_util:alive_objects()].

all_alive_enemy(ActorPos) ->
    alive_pos(all_enemy(ActorPos)).

all_alive_enemy_object(ActorPos) ->
    alive_object(all_enemy(ActorPos)).

all_alive_ally(ActorPos) ->
    alive_pos(all_ally(ActorPos)).

all_alive_ally_object(ActorPos) ->
    alive_object(all_ally(ActorPos)).

all_dead_ally_can_revive(ActorPos) ->
    dead_pos(all_ally(ActorPos)).

-spec alive_pos([Pos::integer()]) -> [NewPos::integer()].

alive_pos(PosList) ->
    AllObjects = [combat_dict:object(Pos)|| Pos <- PosList],
    [combat_util:pos(O) || O <- combat_util:alive_objects(AllObjects)].

alive_object(PosList) ->
    combat_util:alive_objects([combat_dict:object(Pos)|| Pos <- PosList]).

%% @doc 没有禁止复活buff的 死亡目标
dead_pos(PosList) ->
    AllObjects = [combat_dict:object(Pos)|| Pos <- PosList],
    [Pos || FO = #fight_object{pos = Pos, hp = Hp} <- AllObjects, Hp =< 0 andalso combat_buff:has_forbidden_revive(FO) =:= false].


all_enemy(Pos) ->
    case is_a(Pos) of
        true -> combat_dict:all_b();
        false -> combat_dict:all_a()
    end.

is_boss(Pos) -> 
    #fight_object{is_boss = IsBoss} = combat_dict:object(Pos),
    IsBoss.

is_a(?A_GROUP_HALLOWS_POS) -> true;
is_a(?B_GROUP_HALLOWS_POS) -> false;
is_a(?A_GROUP_SPRITE_POS) -> true;
is_a(?B_GROUP_SPRITE_POS) -> false;
is_a(Pos) -> Pos =< ?MAX_PARTICIPANT_NUM.

is_b(?A_GROUP_HALLOWS_POS) -> false;
is_b(?B_GROUP_HALLOWS_POS) -> true;
is_b(?A_GROUP_SPRITE_POS) -> false;
is_b(?B_GROUP_SPRITE_POS) -> true;
is_b(Pos) -> Pos > ?MAX_PARTICIPANT_NUM.

all_a_pos() -> lists:seq(1, ?MAX_PARTICIPANT_NUM).

all_b_pos() -> lists:seq(?MAX_PARTICIPANT_NUM + 1, ?MAX_PARTICIPANT_NUM + ?MAX_PARTICIPANT_NUM).

logic_pos(?A_GROUP_HALLOWS_POS) -> ?A_GROUP_HALLOWS_POS;
logic_pos(?B_GROUP_HALLOWS_POS) -> ?B_GROUP_HALLOWS_POS;
logic_pos(?A_GROUP_SPRITE_POS) -> ?A_GROUP_SPRITE_POS;
logic_pos(?B_GROUP_SPRITE_POS) -> ?B_GROUP_SPRITE_POS;
logic_pos(Pos) when Pos > ?MAX_PARTICIPANT_NUM -> Pos - ?MAX_PARTICIPANT_NUM;
logic_pos(Pos) -> Pos.

ui_pos(?COMBAT_GROUP_A, Pos) -> Pos;
ui_pos(?COMBAT_GROUP_B, Pos) -> Pos + ?MAX_PARTICIPANT_NUM.

%% 行号
col_no(Pos) -> col_no_(logic_pos(Pos)).
col_no_(1) -> 1;
col_no_(2) -> 2;
col_no_(3) -> 3;
col_no_(4) -> 1;
col_no_(5) -> 2;
col_no_(6) -> 3;
col_no_(7) -> 1;
col_no_(8) -> 2;
col_no_(9) -> 3;
col_no_(_) -> 1.

%% 9  6   3    12  15  18
%% 8  5   2    11  14  17
%% 7  4   1    10  13  16
range_pos(1) -> [2,4,5];
range_pos(2) -> [1,3,4,5,6];
range_pos(3) -> [2,5,6];
range_pos(4) -> [1,2,5,7,8];
range_pos(5) -> [1,2,3,4,6,7,8,9];
range_pos(6) -> [2,3,5,8,9];
range_pos(7) -> [4,5,8];
range_pos(8) -> [4,5,6,7,9];
range_pos(9) -> [5,6,8];
range_pos(Pos) when Pos > ?MAX_PARTICIPANT_NUM -> 
    [P + ?MAX_PARTICIPANT_NUM || P <- range_pos(Pos - ?MAX_PARTICIPANT_NUM)].
