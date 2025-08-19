%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 29. 十二月 2016 15:28
%%%-------------------------------------------------------------------
-module(combat_effect).

-include("common.hrl").
-include("combat.hrl").
-include("skill.hrl").
-include("attr.hrl").
-include("formation.hrl").

%% API
-export([split_effect/1, process_skill_effect/6, gen_attr/1, pre_process_effect/2, trigger_passive_effect/5, add_buff_when_dead/3]).

-export([hp/1, hp_max/1, all_ally_atk/1, hp_per/1, compare_val/3, attack/1, cure/1, be_cure/1, to_percentage/1, base_attack/1, base_speed/1, speed/1]).

-export([deduct_hp/2, add_hp/2, reduce_hurt_play/2]).

-export([save_buff_play/6, save_buff_play/7, hurt_after_patience/2, save_effect_play/6]).
-export([toughness/1, is_hurt_hit/2, is_use_skill_limit/3]).


%% @doc 分开技能中的被动效果和非被动效果
-spec split_effect([integer()]) -> {[integer()], [integer()]}.

split_effect(EffectIds) ->
    Fun = fun(Id) ->
            #effect_data{passive_effect = IsPassiveEffect} = skill_data:get_effect(Id),
            IsPassiveEffect =/= none
            end,
    lists:partition(Fun, EffectIds).

%%%%%%%%%%%%%%%%%%%%%%%   处理效果
%% @doc 处理技能的各种效果,结果会通过 combat_util::save_effect_play 存起来
%% by_active | by_passive 是表示这个效果是主动技能的还是被动技能的
%% is_triggered | no_trigger 表示这个效果是触发的还是非触发的，有些主动技能也是触发的
-spec process_skill_effect(APos::integer(), TPos::integer(), #effect_data{}, by_active | by_passive, is_triggered | no_trigger, SKillId::integer()) -> list().

process_skill_effect(APos0, TPos0, EffectData = #effect_data{bid = EffectBid, target_type = TargetType,
    target_num = TargetNum0, condition = Condition, condition_param = ConditionParam, extra_param = ExtraParam, effect_type = EffectType}, ActiveOrPassive, IsTriggered, SkillId) ->
    %% 每个效果在算之前，取最新的Object，然后保存起来，给后面的效果用
    TargetNum1 = target_num_by_buff(ExtraParam, combat_dict:object(APos0), TargetNum0),
    {APos, TPos, TargetNum} = combat_target:reset_skill_target(APos0, TPos0, TargetNum1),
    ?COMBAT_INFO("process_skill_effect ~w target ~w > ~w", [APos, TPos0, TPos]),

    %% todo 如果有配置的 非前效果目标 选目标异常 检查一下 combat_dict:save_ago_effect_target/1 调用后 是否有新的效果干扰

    case combat_target:select_targets(APos, TPos, SkillId, EffectBid, TargetType, TargetNum, ActiveOrPassive) of
        [] ->
            ?COMBAT_INFO("process skill effect targets ~w,~w,~w,~w, []",[APos, TPos, TargetType, EffectData#effect_data.bid]),
            [];
        Targets0 ->
            %% 处理庇佑的特殊情况，把有庇佑的单位放在前面
            Targets = process_hurt_target_sequence(Targets0, EffectType),
            ?COMBAT_INFO("skill ~w targets_num:~w effect select targets ~w ~w ~w, alive_enemy:~w effectid:~w", [SkillId, TargetNum, TargetType, Targets0, Targets, combat_target:all_alive_enemy(APos), EffectData#effect_data.bid]),
            %% 处理伤害前的被动
            case EffectType of
                hurt ->
                    case ActiveOrPassive of 
                        by_active ->
                            combat_dict:save_last_hurt_targets(Targets),
                            combat_dict:save_acc_hurt_targets(Targets),
                            combat_dict:save_acc_once_hurt_target(Targets);
                        _ -> skip 
                    end,
                    [combat_util:trigger_passive_skill(AllyPos, before_ally_be_hurt) || AllyPos <- combat_target:all_alive_ally(TPos)];
                _ -> pass
            end,
            %% @TODO 处理治疗前的效果（用于处群体治疗时，有个效果是跟自身血量有关的，要求全体生效。 如：凯兰崔尔1技能）
            BeforeCureEffectResult =
            case EffectType of
                add_hp ->
                    trigger_passive_effect(APos, TPos, when_before_cure, SkillId, EffectBid);
                _ -> []
            end,
            %% 其他人使用拉条技能时触发
            case is_add_distance_effect(EffectData) of
                true ->
                    case check_effect_condition(APos, TPos, Condition, ConditionParam) of
                        true ->
                            [combat_util:trigger_passive_skill(OtherPos, when_other_use_change_distance_skill)
                                || OtherPos <- combat_target:all_enemy(APos)];
                        false -> ok
                    end;
                false ->
                    ok
            end,

            %% 每个效果在算之前，取最新的Object，然后保存起来，给后面的效果用
            %% OrderId = combat_util:next_order(),
            {EffectFlag, OrderId} = combat_dict:next_effect_order_start(),
            %% todo 设计维纳斯技能时， 处理总伤害分摊，在计算伤害前传入目标数量
            TargetsNum = length(Targets),
            EffectResult = lists:foldl(
                fun(T, Acc) ->
                    %% ?COMBAT_INFO("~w pk ~w buff_list=~w", [APos, T, combat_buff:get_buff_list(T)]),
                    case check_effect_condition(APos, T, Condition, ConditionParam) of
                        true ->
                            combat_dict:add_skill_target(T),
                            combat_dict:clean_be_hurt_of_effect(T),
                            R = do_process_effect(APos, T, EffectData, OrderId, ActiveOrPassive, SkillId, #{effect_result => Acc, targets_num => TargetsNum, cure_effect_result => BeforeCureEffectResult}),
                            case ActiveOrPassive =:= by_active of
                                true ->
                                    save_effect_play_delay(),
                                    case combat_target:is_enemy(APos, T) of
                                        true ->
                                            PrevList = combat_dict:get_round_var({hit_enemy_by_ally, APos}, []),
                                            combat_dict:set_round_var({hit_enemy_by_ally, APos}, lists:usort([T | PrevList]));
                                        false -> ok
                                    end,
                                    IsAllay = combat_target:is_ally(APos, T),
                                    case {combat_dict:object(APos), combat_dict:object(T)} of
                                        {#fight_object{object_type = ?FIGHT_TYPE_SPRITE}, _} -> skip; %% 敌方是精灵 => 跳过
                                        {_, #fight_object{object_type = ?FIGHT_TYPE_SPRITE}} -> skip; %% 我方是精灵 => 跳过
                                        {#fight_object{}, #fight_object{}} when IsTriggered =:= not_trigger, IsAllay =:= false->
                                            combat_util:trigger_passive_skill(T, APos, after_enemy_use_skill);
                                        _ ->
                                            skip
                                    end;
                                _ -> skip 
                            end,
                            case is_list(R) andalso lists:keymember(is_dead, 1, R) of 
                                true ->
                                    combat_util:trigger_passive_skill(APos, T, when_kill_enemy, SkillId);
                                _ -> pass 
                            end,
                            ?COMBAT_INFO("process effect result ~w, pos ~w, effectbid ~w, result ~w",[APos, TPos, EffectData#effect_data.bid, R]),
                            combat_util:save_skill_cd(APos, SkillId, combat_util:combat_round(APos), max(0, list_util:keyfind(skill_cd, ExtraParam, 1) - 1)),
                            save_effect_result(APos, T, R, Acc);
                        false -> Acc
                    end
                end, [], Targets),
            combat_dict:next_effect_order_end(EffectFlag),

            ?COMBAT_INFO("process skill effect targets ~w, effectid ~w, result ~w", [Targets, EffectData#effect_data.bid, EffectResult]),

            case list_util:keyfind(total_hurt, EffectResult, 0) of
                0 -> pass;
                TotalHurt ->
                    combat_dict:save_last_hurt(TotalHurt)
%%                    case ActiveOrPassive of
%%                        by_active ->
%%                            combat_util:trigger_passive_skill(APos, TPos, after_hurt_effect);
%%                        _ -> skip
%%                    end
            end,
            case lists:keymember(is_dead, 1, EffectResult) of
                false -> pass;
                _ ->
                    trigger_passive_effect(APos, TPos, when_kill_enemy, SkillId, EffectBid) 
            end,

            handle_effect_result(APos, TPos, EffectResult, IsTriggered, SkillId, EffectBid, ActiveOrPassive),

            case list_util:keyfind(total_hurt, EffectResult, 0) of
                0 -> pass;
                _ ->
                    case ActiveOrPassive of
                        by_active ->
                            combat_util:trigger_passive_skill(APos, TPos, after_hurt_effect);
                        _ -> skip
                    end
            end,

            combat_dict:save_ago_effect_target(Targets0),
            case EffectType of
                hurt ->
                    case ActiveOrPassive of
                        by_active -> combat_dict:pop_acc_once_hurt_target();
                        _ -> skip
                    end;
                _ ->
                    skip
            end,
            EffectResult
    end.


%% 有些效果在对目标生效前处理，比如change_effect_id
-spec pre_process_effect(Pos::integer(), EffectId::integer()) -> [#effect_data{}].

pre_process_effect(Pos, EffectId) ->
    EffectData = #effect_data{effect_type = EffectType, effect_param = Param} = skill_data:get_effect(EffectId),
    pre_process_effect_(Pos, EffectData, EffectType, Param).

%% @doc "加被动技能的战斗属性 比如血量少多少，加速度多少"
-spec gen_attr(FO::#fight_object{}) -> Attr::[any()].

gen_attr(FO) ->
    Effects = attr_effects(FO#fight_object.passive_skills),
    attr_of_effect(FO, Effects).

%% @doc 加临时属性
%% 比如一个被动技能 对血量高于多少的 伤害提升，临时加伤害提升的属性

add_temporary_attr(FO, []) -> FO;
add_temporary_attr(FO, TemporaryAttr0) ->
    TemporaryAttr = [{Key,Val} || {Key,Val} <- TemporaryAttr0, attr_data:attr_atom2id(Key) =/= 0],
    Attr1 = combat_buff:gen_attr(FO),
    Attr2 = combat_effect:gen_attr(FO),
    FightA = attr_calc:apply_attr_in_combat(FO#fight_object.base_attr, Attr1 ++ Attr2 ++ TemporaryAttr),
    FO#fight_object{fight_attr = FightA}.



%%%%%%%%%%%%%%%%%%%%%%%%..................................................
%%%%%%....................................................................

%% @doc 存一些需要用到的效果结果 ,Target是效果的目标

save_effect_result(APos, Target, Val, Result) when is_integer(Val) ->
    save_effect_result_(APos, Target, Val, Result);
save_effect_result(_APos, _Target, [], Result) -> Result;
save_effect_result(APos, Target, [H | T], Result) ->
    NewResult = save_effect_result_(APos, Target, H, Result),
    save_effect_result(APos, Target, T, NewResult);
save_effect_result(_APos, _Target, _, Result) -> Result.


%% @doc 存效果造成的伤害
save_effect_result_(APos, Target, Hurt, Result) when is_integer(Hurt) andalso Hurt > 0 ->
    save_effect_result_(APos, Target, {be_hurt, Hurt}, Result);

save_effect_result_(_APos, Target, {be_hurt, Hurt}, Result) ->
    Result1 = case lists:keyfind(total_hurt, 1, Result) of
                  false -> [{total_hurt, Hurt} | Result];
                  {total_hurt, OldHurt} ->
                      lists:keyreplace(total_hurt, 1, Result, {total_hurt, OldHurt + Hurt})
              end,
    case lists:keyfind(be_hurt, 1, Result1) of
        false -> [{be_hurt, [Target]} | Result1];
        {be_hurt, PosBeHurted} ->
            lists:keyreplace(be_hurt, 1, Result1, {be_hurt, [Target | lists:delete(Target, PosBeHurted)]})
    end;

save_effect_result_(_APos, Target, {when_self_be_control, Pos}, Result) ->
    case lists:keyfind(when_self_be_control, 1, Result) of
        false -> [{when_self_be_control, [Target]} | Result];
        {when_self_be_control, List} ->
            lists:keyreplace(when_self_be_control, 1, Result, {when_self_be_control, List ++ [Pos]})
    end;

%% 临时加的属性
save_effect_result_(_APos, _Target, {temporary_attr, Attr}, Result) when is_list(Attr) ->
    case lists:keyfind(temporary_attr, 1, Result) of
        false -> [{temporary_attr, Attr} | Result];
        {temporary_attr, OriAttr} ->
            lists:keyreplace(temporary_attr, 1, Result, {temporary_attr, OriAttr ++ Attr})
    end;
%% 保存被暴击的目标
save_effect_result_(_APos, _Target, {is_crit, Targets}, Result) ->
    case lists:keyfind(is_crit, 1, Result) of
        false -> [{is_crit, Targets} | Result];
        {is_crit, OldTargets} ->
            lists:keyreplace(is_crit, 1, Result, {is_crit, OldTargets ++ Targets})
    end;

%% 被魅惑的目标
save_effect_result_(_APos, _Target, {target_after_charm, _Target} = H, Result) ->
    [H | Result];

save_effect_result_(_APos, _Target, {is_dead, DeadList} = H, Result) when DeadList =/= [] ->
    case lists:keyfind(is_dead, 1, Result) of
        false -> [H | Result];
        {is_dead, OldList} ->
            lists:keyreplace(is_dead, 1, Result, {is_dead, DeadList ++ OldList})
    end;

save_effect_result_(_APos, _Target, {distance_changed, Per} = H, Result) ->
    case lists:keyfind(distance_changed, 1, Result) of
        false ->
            [H | Result];
        {distance_changed, OldPer} ->
            lists:keyreplace(distance_changed, 1, Result, {distance_changed, OldPer + Per})
    end;

save_effect_result_(_APos, _Target, {max_hurt, Hurt} = H, Result) ->
    case lists:keyfind(max_hurt, 1, Result) of
        false ->
            [H | Result];
        {max_hurt, OldHurt} ->
            lists:keyreplace(max_hurt, 1, Result, {max_hurt, OldHurt + Hurt})
    end;

save_effect_result_(_APos, _Target, {is_against_effect, AgainstList} = H, Result) ->
    case lists:keyfind(is_against_effect, 1, Result) of
        false ->
            [H | Result];
        {is_against_effect, OldList} ->
            lists:keyreplace(is_against_effect, 1, Result, {is_against_effect, OldList ++ AgainstList})
    end;

save_effect_result_(_APos, _Target, {is_effect_curse, _Pos} = _H, Result) ->
    [{is_effect_curse, true} | lists:delete({is_effect_curse, true}, Result)];

save_effect_result_(_APos, _Target, _, Result) -> Result.


%% 处理一个效果的结果
handle_effect_result(_APos, _TPos, [], _IsTriggered, _SkillId, _EffectBid, _ActiveOrPassive) -> ok;

%% 造成暴击
handle_effect_result(APos, TPos, [{is_crit, Targets} | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive = by_active) when is_list(Targets) ->
    combat_dict:save_targets_be_crit(Targets),
    trigger_passive_effect(APos, TPos, when_crit, SkillId, EffectBid),
    combat_util:trigger_passive_skill(APos, TPos, when_crit, SkillId),
    combat_util:trigger_passive_skill(TPos, APos, after_be_crit),
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive);

handle_effect_result(APos, TPos, [{distance_changed, Per} | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive = by_active) when Per < 0 ->
    combat_dict:save_distance_cleared(erlang:abs(Per)),
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive);

handle_effect_result(APos, TPos, [{be_hurt, Targets} | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive) when is_list(Targets) ->
    combat_util:trigger_passive_skill(APos, TPos, after_create_hurt, SkillId, #{active_or_passive => ActiveOrPassive}),
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive);

%% 自己被控制
handle_effect_result(APos, TPos, [{when_self_be_control, Targets} | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive) when is_list(Targets) ->
    [combat_util:trigger_passive_skill(TempTPos, TempTPos, when_self_be_control) || TempTPos <- Targets],
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive);

%% 抵抗效果触发
handle_effect_result(APos, TPos, [{is_against_effect, AgainstList} | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive) ->
    [combat_util:trigger_passive_skill(TempTPos, TempAPos, when_against_effect) || {TempTPos, TempAPos} <- AgainstList],
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive);

%% 破咒
handle_effect_result(APos, TPos, [{is_effect_curse, _} | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive) ->
    L = combat_dict:get_rand_begin_all_dps(),
    case lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_b(PosTemp)]) > 0 of
        true ->
            [combat_util:trigger_passive_skill(Pos2, Pos2, when_rand_begin_buff_dps) || Pos2 <- combat_dict:all_a(), not combat_util:is_dead(Pos2)];
        _ ->
            skip
    end,
    case lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_a(PosTemp)]) > 0 of
        true ->
            [combat_util:trigger_passive_skill(Pos2, Pos2, when_rand_begin_buff_dps) || Pos2 <- combat_dict:all_b(), not combat_util:is_dead(Pos2)];
        _ ->
            skip
    end,
    combat_dict:erase_rand_begin_all_dps(),
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive);

handle_effect_result(APos, TPos, [_ | T], IsTriggered, SkillId, EffectBid, ActiveOrPassive) ->
    handle_effect_result(APos, TPos, T, IsTriggered, SkillId, EffectBid, ActiveOrPassive).


%%%%%%%%%%% ........................................
%% @doc换技能效果这个效果提前算是因为群攻的所有目标的效果id需要一样
-spec pre_process_effect_(integer(), Effect::#effect_data{}, atom, Param::[any()]) ->
    [#effect_data{}].

pre_process_effect_(_Pos, #effect_data{base_hit = Hit}, change_effect_id, Param) ->
    case util:rand(1, ?BASE_DATA) =< Hit of 
        true ->
            {NewEffectIds, _Per} = util:rand_list(Param,2),
            [skill_data:get_effect(Id) || Id <- NewEffectIds];
        _ ->
            []
    end;
pre_process_effect_(Pos, _Effect, cond_effect_id, [{ally_has_die, EffectIds1, EffectIds2}]) ->
    case combat_target:all_dead_ally_can_revive(Pos) of 
        [_ | _] -> 
            [skill_data:get_effect(Id) || Id <- EffectIds1];
        _ ->
            [skill_data:get_effect(Id) || Id <- EffectIds2] 
    end;
	
pre_process_effect_(_Pos, _Effect, cond_effect_id, [{rand_effect, Rand, EffectIds1, EffectIds2}]) ->
    case util:rand(1, ?BASE_DATA) =< Rand of 
        true -> 
            [skill_data:get_effect(Id) || Id <- EffectIds1];
        _ ->
            [skill_data:get_effect(Id) || Id <- EffectIds2] 
    end;
pre_process_effect_(Pos, _Effect, cond_effect_id, [{buff, BuffGroup, EffectIds1, EffectIds2}]) ->
    case combat_buff:has_buff_by_group(Pos, BuffGroup) of 
        true -> 
            [skill_data:get_effect(Id) || Id <- EffectIds1];
        _ ->
            [skill_data:get_effect(Id) || Id <- EffectIds2] 
    end;
pre_process_effect_(Pos, _Effect, cond_effect_id, [{by_buff_num, BuffGroup, RandListT}]) ->
    AllBuff = combat_buff:get_buff_list(Pos),
    Num = length([CBuff || CBuff = #combat_buff{group = Group} <- AllBuff, Group == BuffGroup]),
    RandList = lists:reverse(lists:keysort(1, RandListT)),
    case [{NeedNumT, EffectIdsT} || {NeedNumT, EffectIdsT} <- RandList, Num >= NeedNumT] of
        [{_, EffectIds} |_] ->
            [skill_data:get_effect(Id) || Id <- EffectIds];
        _ ->
            {_, EffectIds} = lists:last(RandList),
            [skill_data:get_effect(Id) || Id <- EffectIds]
    end;
pre_process_effect_(APos, _Effect, cond_effect_id, [{dual_buff_rand_self, BuffGroupA, BuffGroupB, EffectIdsA, EffectIdsB, OtherEffectIds}]) ->
    %% 检查【自身（APos）】是否拥有两组Buff（而非目标）
    HasA = combat_buff:has_buff_by_group(APos, BuffGroupA),  %% APos为技能释放者位置
    HasB = combat_buff:has_buff_by_group(APos, BuffGroupB),
    ?COMBAT_INFO("自身双Buff检测：APos=~w, 组A=~w（~w）, 组B=~w（~w）", [APos, BuffGroupA, HasA, BuffGroupB, HasB]),

    case {HasA, HasB} of
        {true, false} ->
            %% 自身仅拥有A组Buff → 使用A组效果
            [skill_data:get_effect(Id) || Id <- EffectIdsA];
        {false, true} ->
            %% 自身仅拥有B组Buff → 使用B组效果
            [skill_data:get_effect(Id) || Id <- EffectIdsB];
        {true, true} ->
            %% 自身同时拥有两组Buff → 随机选择一组
            case util:rand(1, 2) of
                1 -> [skill_data:get_effect(Id) || Id <- EffectIdsA];
                2 -> [skill_data:get_effect(Id) || Id <- EffectIdsB]
            end;
        {false, false} ->
            %% 自身两组Buff都没有 → 使用备选效果
            case OtherEffectIds of
                [] -> [];
                _ -> [skill_data:get_effect(util:rand_list(OtherEffectIds))]
            end
    end;
	pre_process_effect_(_Pos, Effect, _, _) ->
    [Effect].


%% 检测效果的条件，是否能用这个效果

check_effect_condition(_APos, _TPos, none, _ConditionParam) -> true;

%% @doc 属性比较，Attrname 是属性表里面的任何属性
check_effect_condition(APos, TPos, compare_attr, {AttrName, Compare}) ->
    check_effect_condition(APos, TPos, compare_attr, {AttrName, Compare, 1000});

check_effect_condition(APos, TPos, compare_attr, {AttrName, Compare, Param}) ->
    compare_val(attr(APos, AttrName), attr(TPos, AttrName) * Param div ?BASE_DATA, Compare);

%% @doc 目标状态，目标有负面buff
check_effect_condition(_APos, TPos, target_state, {buff, negative}) ->
    combat_buff:has_negative_buff(TPos);

%% @doc 目标状态，目标有增益buff
check_effect_condition(_APos, TPos, target_state, {buff, positive}) ->
    combat_buff:has_positive_buff(TPos);

%% @doc 目标状态， 指定buff组buff总计大于等于X个
check_effect_condition(_APos, TPos, target_state, {buff_num, GroupId, Num}) ->
    combat_buff:all_buff_num_by_group(TPos, GroupId) >= Num;

%% 判断目标是敌方
check_effect_condition(APos, TPos, target_state, {enemy, 1}) ->
    lists:member(TPos, combat_target:all_enemy(APos));
%% 判断目标是友方
check_effect_condition(APos, TPos, target_state, {ally, 1}) ->
    lists:member(TPos, combat_target:all_ally(APos));
%% @doc 目标状态， 目标被控制
check_effect_condition(_APos, TPos, target_state, {buff, dizzy}) ->
    combat_buff:has_dizzy(combat_dict:object(TPos));

%% @doc 目标状态， 目标有护盾
check_effect_condition(_APos, TPos, target_state, has_shield) ->
    combat_buff:has_shield(combat_dict:object(TPos));

check_effect_condition(APos, _TPos, self_state, {is_dead}) ->
    combat_util:is_dead(APos);

%% 鬼魂效果
check_effect_condition(APos, TPos, self_state, {trigger_ghost, SkillGroup}) ->
    combat_util:is_dead(APos) andalso not combat_util:has_passive_skill(TPos, SkillGroup);

%% 自身没带混乱buff
check_effect_condition(APos, _TPos, self_state, {buff, no_confusion}) ->
    not combat_buff:has_confusion(combat_dict:object(APos));

check_effect_condition(_APos, TPos, target_state, {buff, BuffGroup}) ->
    ?COMBAT_INFO("~w buff_list=~w", [TPos, combat_buff:get_buff_list(TPos)]),
    combat_buff:has_buff_by_group(TPos, BuffGroup);

check_effect_condition(_APos, TPos, target_state, {buff_style, Style}) ->
    BuffList = combat_buff:get_buff_list(TPos),
    lists:keymember(Style, #combat_buff.positive_or_negative, BuffList);

check_effect_condition(_APos, TPos, target_state, {buff_styles, Styles}) ->
    combat_buff:has_buff_by_style(combat_dict:object(TPos), Styles);

check_effect_condition(_APos, TPos, target_state, {not_buff_styles, Styles}) ->
    not combat_buff:has_buff_by_style(combat_dict:object(TPos), Styles);

check_effect_condition(_APos, TPos, target_state, {reduce_buff_styles, Styles}) ->
    combat_buff:has_buff_by_style(combat_dict:get_reduce_buff_list(TPos), Styles);

check_effect_condition(_APos, TPos, target_state, {not_reduce_buff_styles, Styles}) ->
    not combat_buff:has_buff_by_style(combat_dict:get_reduce_buff_list(TPos), Styles);

check_effect_condition(_APos, TPos, target_state, {skill, SkillGroup}) ->
    combat_util:has_passive_skill(TPos, SkillGroup);
%% 目标不拥有指定buff
check_effect_condition(_APos, TPos, target_state, {no_buff, BuffGroup}) ->
    combat_buff:has_buff_by_group(TPos, BuffGroup) =:= false;

%% 自身不拥有指定buff中的任意一个（只要没有其中一个就满足条件）
check_effect_condition(APos, _TPos, self_state, {no_buff, BuffGroups}) when is_list(BuffGroups) ->
    lists:any(fun(BuffGroup) ->
        combat_buff:has_buff_by_group(APos, BuffGroup) =:= false
    end, BuffGroups);
%% 自身不拥有指定buff中的任意一个（必须全部都没有才满足条件）
check_effect_condition(APos, _TPos, self_state, {no_all_buff, BuffGroups}) when is_list(BuffGroups) ->
    lists:all(fun(BuffGroup) ->
        combat_buff:has_buff_by_group(APos, BuffGroup) =:= false
    end, BuffGroups);


%% 自身不拥有单个指定buff
check_effect_condition(APos, _TPos, self_state, {no_buff, BuffGroup}) ->
    combat_buff:has_buff_by_group(APos, BuffGroup) =:= false;

%% @doc 目标状态，目标阵营
check_effect_condition(_APos, TPos, target_state, {camp_type, CampType}) ->
    camp_type(combat_dict:object(TPos)) == CampType;

%% @doc 目标状态，目标职业
check_effect_condition(_APos, TPos, target_state, {career_type, CareerType}) when is_list(CareerType) ->
    lists:member(career(combat_dict:object(TPos)), CareerType);
check_effect_condition(_APos, TPos, target_state, {career_type, CareerType}) ->
    career(combat_dict:object(TPos)) == CareerType;

%% @doc 目标状态，非目标职业
check_effect_condition(_APos, TPos, target_state, {no_career_type, CareerType}) ->
    career(combat_dict:object(TPos)) =/= CareerType;

%% @doc 目标状态，目标血量比例
check_effect_condition(_APos, TPos, target_state, {hp_per, Compare, Val}) ->
    ?COMBAT_INFO("target hp per ~w, ~w,~w", [hp_per(TPos), Compare, Val]),
    compare_val(hp_per(TPos), Val, Compare);


%% 自身buff
check_effect_condition(APos, _TPos, self_state, {buff_style, Style}) ->
    BuffList = combat_buff:get_buff_list(APos),
    lists:keymember(Style, #combat_buff.positive_or_negative, BuffList);
	

%% @doc 自身状态，自身阵营
check_effect_condition(APos, _TPos, self_state, {camp_type, CampType}) ->
    camp_type(combat_dict:object(APos)) == CampType;







%% 自身状态 速度大于对方全体
check_effect_condition(APos, _TPos, self_state, {camp_alive_enemy_max_val, AttrName, Compare}) ->
    case combat_target:all_alive_enemy(APos) of 
        [] -> false;
        AllList ->
            MaxVal = lists:max([attr(Pos, AttrName) || Pos <- AllList]),
            compare_val(attr(APos, AttrName), MaxVal, Compare) 
    end;

%% 自身本回合未出手
check_effect_condition(APos, _TPos, self_state, round_no_action) ->
    case combat_dict:get_round_var({round_action_pos, APos}, ?false) of
        ?false -> true;
        _ -> false
    end;

%% 自身指定buff数量
check_effect_condition(APos, _TPos, self_state, {buff_num, BuffGroup, Num}) ->
    BuffList = combat_buff:get_buff_list(APos),
    length([Buff || Buff = #combat_buff{group = Group} <- BuffList, Group == BuffGroup]) >= Num;
	
%% 自身拥有任意一个指定buff
check_effect_condition(APos, _TPos, self_state, {buff_any, BuffGroups}) ->
    BuffList = combat_buff:get_buff_list(APos),
    lists:any(
        fun(BuffGroup) ->
            lists:any(
                fun(#combat_buff{group = Group}) ->
                    Group == BuffGroup
                end,
                BuffList
            )
        end,
        BuffGroups
    );

%% 自身拥有全部指定buff
check_effect_condition(APos, _TPos, self_state, {buff_all, BuffGroups}) ->
    BuffList = combat_buff:get_buff_list(APos),
    lists:all(
        fun(BuffGroup) ->
            lists:any(
                fun(#combat_buff{group = Group}) ->
                    Group == BuffGroup
                end,
                BuffList
            )
        end,
        BuffGroups
    );





%% @doc 自身状态，自身血量比例
check_effect_condition(APos, _TPos, self_state, {hp_per, Compare, Val}) ->
    ?COMBAT_INFO("self hp per ~w, ~w,~w", [hp_per(APos), Compare, Val]),
    compare_val(hp_per(APos), Val, Compare);

check_effect_condition(APos, _TPos, when_temp_be_hurt_more_than, Per) when is_integer(Per) ->
    BeHurt = combat_dict:get_temp_be_hurt(APos),
    ?COMBAT_INFO("when be hurt more than ~w, ~w,~w, ~w", [APos, Per, BeHurt, hp_max(APos)]),
    BeHurt >= hp_max(APos) * Per div ?BASE_DATA;

check_effect_condition(APos, _TPos, when_be_hurt_more_than, Per) when is_integer(Per) ->
    BeHurt = combat_dict:be_hurt_of_effect(APos),
    ?COMBAT_INFO("when be hurt more than ~w, ~w,~w, ~w", [APos, Per, BeHurt, hp_max(APos)]),
    BeHurt >= hp_max(APos) * Per div ?BASE_DATA;

check_effect_condition(_APos, TPos, when_hurt_more_than, Per) when is_integer(Per) ->
    BeHurt = combat_dict:be_hurt_of_effect(TPos),
    ?COMBAT_INFO("when ~w  hurt more than ~w, ~w,~w, ~w", [_APos, TPos, Per, BeHurt, hp_max(_APos)]),
    BeHurt >= hp_max(TPos) * Per div ?BASE_DATA;

%% @doc 自身状态，我方出手顺序
check_effect_condition(APos, _TPos, self_state, {order, Compare, Val}) ->
    AllAPos = combat_dict:all_a(),
    AllTPos = combat_dict:all_b(),

    AllPos = util:if_true(lists:member(APos, AllAPos), AllAPos, AllTPos),
    OrderList = combat_dict:order_list(),
    AOrderList = [Pos|| Pos <- OrderList, lists:member(Pos, AllPos)],
    compare_val(list_util:index(APos, AOrderList), Val, Compare);

%% @doc 已方存在英雄 
check_effect_condition(APos, _TPos, ally, {partner, Val}) ->
    L = combat_target:all_alive_ally_object(APos),
    ?COMBAT_INFO("ally_has_partner, Val:~w list:~w", [Val, [F#fight_object.object_bid || F <- L]]),
    lists:keymember(Val, #fight_object.object_bid, L);

%% @doc 敌方存在英雄 
check_effect_condition(APos, _TPos, enemy, {partner, Val}) ->
    L = combat_target:all_alive_enemy_object(APos),
    ?COMBAT_INFO("ally_has_partner, Val:~w list:~w", [Val, [F#fight_object.object_bid || F <- L]]),
    lists:keymember(Val, #fight_object.object_bid, L);

%% 设置前置
check_effect_condition(APos, _TPos, pre_cond, {set_cond, Val}) ->
    combat_dict:set_round_var({pre_cond, APos}, Val),
    true;

check_effect_condition(APos, _TPos, pre_cond, {check_cond, Val}) ->
    combat_dict:get_round_var({pre_cond, APos}, 0) =:= Val;

check_effect_condition(_APos, _TPos, _Condition, _Param) ->
    ?ERR("effect condition not check ~w,~w",[_Condition, _Param]),
    false.

compare_val(ValA, ValB, 'mod2') -> ValA rem 2 =:= ValB;
compare_val(ValA, ValB, 'mod3') -> ValA rem 3 =:= ValB;
compare_val(ValA, ValB, 'mod4') -> ValA rem 4 =:= ValB;
compare_val(ValA, ValB, 'mod5') -> ValA rem 5 =:= ValB;
compare_val(ValA, ValB, 'mod6') -> ValA rem 6 =:= ValB;
compare_val(ValA, ValB, 'mod7') -> ValA rem 7 =:= ValB;
compare_val(ValA, ValB, 'mod8') -> ValA rem 8 =:= ValB;
compare_val(ValA, ValB, '>') -> ValA > ValB;
compare_val(ValA, ValB, '>=') -> ValA >= ValB;
compare_val(ValA, ValB, '=') -> ValA =:= ValB;
compare_val(ValA, ValB, '<') -> ValA < ValB;
compare_val(ValA, ValB, '<=') -> ValA =< ValB;
compare_val(ValA, ValB, '=<') -> ValA =< ValB.


%% @doc 伤害命中和效果命中分开, 返回最终伤害值
-spec do_process_effect(APos::integer(), TPos::integer(), #effect_data{}, OrderId::integer(), by_active | by_passive, SkillId::integer(), AccEffect::#{}) -> Hurt::integer() | [any()] | any().

do_process_effect(APos, TPos, EffectData = #effect_data{effect_type = hurt, hurt_type = HurtType, bid = EffectBid, effect_param = Params}, OrderId, ActiveOrPassive, SkillId, _AccEffect = #{targets_num := TargetsNum}) ->
    %% 在计算谁出手时，已经计算了object的fight_attr
    AO = combat_dict:object(APos),
    TO = combat_dict:object(TPos),

    TemporaryAddHit = combat_dict:get_temporary_add_hit(),
    case is_hurt_hit(AO, TO, TemporaryAddHit) of
        true ->
            %% 是否是无敌状态
            case combat_buff:has_invincible(APos, TO) of
                {true, BuffPlay} ->
                    SleepBuffPlay = combat_buff:attack_buff(APos, TPos),
                    %% 判断是否触发致盲
                    %% IsEffectHit 表示 是否效果命中，如果是?false, 表示被抵抗了
                    {{IsEffectHit, BuffWhenHurt, AgainstResult}, IsCrit} =
                        case combat_buff:has_blinding(AO) of
                            false ->
                                IsCrit0 = util:atom_to_int(is_crit(AO, TO)),
                                {add_buff_when_hurt(APos, TPos, EffectData, SkillId),IsCrit0};
                            _R -> {{?true, [], []}, ?false}
                        end,
                    OtherMaps = #{is_crit => IsCrit,
                        is_hit => IsEffectHit,
                        hp_changed => 0,
                        is_dead => ?false,
                        buff_list => BuffPlay ++ SleepBuffPlay ++ BuffWhenHurt
                    },
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps),
                    combat_util:trigger_passive_skill(TPos, APos, when_be_hurt),

                    combat_dict:del_other_num_hurt_per(),

                    %% 打无敌盾也要计算是不是暴击
                    case IsCrit of
                        ?false -> [{be_hurt, 0} | AgainstResult];
                        ?true ->
%%                            combat_util:trigger_passive_skill(TPos, APos, after_be_crit),
                            [{be_hurt, 0}, {is_crit, [TPos]} | AgainstResult]
                    end;
                false ->
                    case is_behead(AO, TO, Params) of
                        {true, HurtT} ->
                            %% 扣血
                            Hurt = HurtT + 2,
                            IsDead = deduct_hp(TPos, Hurt + 2),

                            %% 伤害统计
                            combat_statistics:add_hurt(APos, TPos, Hurt),

                            %% 伤害里面加buff
                            {IsEffectHit, BuffToAdd, AgainstResult} = add_buff_when_hurt(APos, TPos, EffectData, SkillId),

                            %% 记录剩余血量千分比，用于触发被动用
                            combat_dict:save_hp_per_after_hurt({TPos, hp_per(TPos)}),

                            CampRestrain = util:if_true(combat_halo_data:get_camp_type_dam({camp_type(AO), camp_type(TO)}) > 0, 1, 0),

                            OtherMaps = #{is_crit => ?false,
                                is_hit => IsEffectHit,
                                hp_changed => -Hurt,
                                is_dead => util:atom_to_int(IsDead),
                                buff_list => BuffToAdd,
                                is_blind => util:atom_to_int(false),
                                camp_restrain => CampRestrain
                            },
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps),

                            %% 临时加属性的播报
                            [save_effect_play(TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap)||
                                {TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap} <- combat_dict:temporary_effect_play()],

                            DeadList = util:if_true(IsDead, [{TPos, APos}], []),

                            %% TPos在这次技能中收到的总的伤害
                            OldHurt = combat_dict:hurt_of_skill(TPos),
                            combat_dict:save_hurt_of_skill(TPos, OldHurt + Hurt),
                            combat_dict:save_be_hurt_of_effect(TPos, Hurt),
                            case ActiveOrPassive =:= by_active of
                                true ->
                                    trigger_passive_effect(APos, TPos, when_hurt_more_than, SkillId, EffectBid, OldHurt + Hurt),

                                    combat_util:trigger_passive_skill(TPos, APos, when_be_hurt),
                                    combat_util:trigger_passive_skill(APos, TPos, when_after_hurt),

                                    case combat_dict:get_round_var({when_after_hurt_once, APos}, 0) of
                                        0 ->
                                            combat_dict:acc_round_var({when_after_hurt_once, APos}, 1),
                                            combat_util:trigger_passive_skill(APos, TPos, when_after_hurt_once);
                                        _ -> skip
                                    end;
                                _ -> skip
                            end,
                            combat_dict:del_other_num_hurt_per(),

                            %% TODO: 有可能不用判断 by_active
                            [{be_hurt, HurtT}, {is_dead, DeadList} | AgainstResult];
                        _ ->
                            EffectResult = case ActiveOrPassive of
                                               by_active ->
                                                   put(combat_effect_add_buff_type, when_hurt),
                                                   EffectResultT = combat_util:trigger_passive_skill(APos, TPos, when_hurt, SkillId),

                                                   EffectResultT_0 =
                                                       case combat_dict:get_round_var({when_hurt_hurt_once, APos, TPos}, 0) of
                                                           0 ->
                                                               combat_dict:acc_round_var({when_hurt_hurt_once, APos, TPos}, 1),
                                                               combat_util:trigger_passive_skill(APos, TPos, when_hurt_hurt_once);
                                                           _ -> []
                                                       end,
                                                   erase(combat_effect_add_buff_type),

                                                   EffectResultT ++ EffectResultT_0;
                                               _ -> []
                                           end,

                            TemporaryAttr0 = lists:flatten([TAttr || {temporary_attr, TAttr} <- EffectResult]),
                            EffectResult1 = trigger_passive_effect(APos, TPos, when_hurt, SkillId, EffectBid),
                            TemporaryAttr1 = lists:flatten([TAttr || {temporary_attr, TAttr} <- EffectResult1]),
                            EffectResult3 = lists:concat([combat_util:trigger_passive_skill(Pos1, TPos, when_ally_hurt) || Pos1 <- combat_target:other_ally(APos)]),
                            TemporaryAttr3 = lists:flatten([TAttr || {temporary_attr, TAttr} <- EffectResult3]),
                            EffectResult4 = combat_util:trigger_passive_skill(TPos, APos, limit_pos_any_alive),
                            TemporaryAttr4 = lists:flatten([TAttr || {temporary_attr, TAttr} <- EffectResult4]),
                            TemporaryAttr = TemporaryAttr0 ++ TemporaryAttr1 ++ TemporaryAttr3 ++ TemporaryAttr4,

                            ToEffectResult1 = combat_util:trigger_passive_skill(TPos, APos, will_be_hurt),
                            ToEffectResult2 = combat_util:trigger_passive_skill(TPos, APos, when_be_hurt_or_be_cure),
                            ToTemporaryAttr1 = lists:flatten([TAttr || {temporary_attr, TAttr} <- ToEffectResult1]),
                            ToTemporaryAttr2 = lists:flatten([TAttr || {temporary_attr, TAttr} <- ToEffectResult2]),
                            ToTemporaryAttr = ToTemporaryAttr1 ++ ToTemporaryAttr2,
                            ?COMBAT_INFO("passive effect ~w,~w,~w  ~w",[EffectResult1, EffectResult3, TemporaryAttr, ToTemporaryAttr]),

                            %% 临时加属性效果里面附加的伤害
                            HurtOfTemAttr = list_util:keyfind(attr, TemporaryAttr, []),
                            HurtOfTargetTemAttr = list_util:keyfind(target_attr, TemporaryAttr, []),

                            AttrToObject = [A || A = {Key, _} <- TemporaryAttr, not lists:member(Key, special_temporary_attr())],

                            AO1 = add_temporary_attr(combat_dict:object(APos), AttrToObject),

                            %% todo 维纳斯技能，计算技能目标数量
                            TargetsNum1 = case list_util:keyfind(hurt_by_target_num, Params, false) of
                                              true -> TargetsNum;
                                              _ -> 1
                                          end,

                            %% 攻击的伤害系数
                            Coefficient = get_hurt_coefficient(APos, TPos, Params, TargetsNum1),
                            %% 属性影响伤害
                            HurtOfAttr = list_util:keyfind(attr, Params, []),

                            HurtOfTargetAttr = list_util:keyfind(target_attr, Params, []),

                            HurtOfTargetAttrByCareer = list_util:keyfind(target_attr_by_career, Params, []),

                            MaxHurt = attack(AO1) * list_util:keyfind(max_hurt, Params, 0) div ?BASE_DATA,

                            AttrToObjectT = [A || A = {Key, _} <- ToTemporaryAttr, not lists:member(Key, special_temporary_attr())],
                            TO1 = add_temporary_attr(combat_dict:object(TPos), AttrToObjectT),
                            %% 附加值
                            Extra = list_util:keyfind(extra, Params, 0),

                            IgnoreInTAttr = list_util:keyfind(ignore_def, TemporaryAttr, 0),
                            %% 无视防御
                            IgnoreDef = list_util:keyfind(ignore_def, Params, 0) + IgnoreInTAttr,
                            %% 无视护盾
                            IgnoreShield = list_util:keyfind(ignore_shield, TemporaryAttr, 0),
                            %% (对方身上有特定的buff会有额外伤害)
                            EnhanceByGroup = list_util:keyfind(enhance_by_buff, Params, {}),
                            ExtraEnhance1 = combat_buff:enhance_by_buff(TO1, EnhanceByGroup),

                            %% 增益，减益或者控制buff的时候伤害提升
                            EnhanceByStyle = list_util:keyfind(enhance_by_buff_style, Params, {}),
                            ExtraEnhance2 = combat_buff:enhance_by_buff_style(TO1, EnhanceByStyle),

                            %% 判断是否触发致盲
                            {IsBlinding, HurtDec} = case combat_buff:has_blinding(AO) of
                                                        false -> {false, 0};
                                                        R -> R
                                                    end,

                            %% 真实附加的属性伤害 最初的真实伤害，物连不会伤害减半
                            RealHurtOfTemAttr = list_util:keyfind(real_attr, Params, []),
                            TarRealHurtOfTemAttr = list_util:keyfind(real_target_attr, Params, []),

                            %% todo 真实附加的属性伤害2, 物连会伤害减半 在修改时real_attr影响较多 所以新增字段来处理
                            RealHurtOfTemAttr2 = list_util:keyfind(real_attr2, Params, []),
                            TarRealHurtOfTemAttr2 = list_util:keyfind(real_target_attr2, Params, []),

                            %% 治疗己方后对敌方造成伤害处理(51活动boss技能)
                            RealCurePer = list_util:keyfind(real_last_cure, Params, 0),
                            LastCure = combat_dict:get_last_cure(),
                            RealCureDps = util:floor(RealCurePer * LastCure / ?BASE_DATA),

                            %% calc_hurt 执行完后有可能改变TO，后面的计算重新取object
                            {IsCrit, Hurt0_0_2, BuffAbsorbHurt, BuffPlays} = calc_hurt(AO1, TO1, SkillId, HurtType, Coefficient,
                                Extra, IgnoreDef, ExtraEnhance1 + ExtraEnhance2, {IsBlinding, HurtDec}, HurtOfAttr ++ HurtOfTemAttr,
                                HurtOfTargetAttr ++ HurtOfTargetTemAttr, HurtOfTargetAttrByCareer, MaxHurt, RealHurtOfTemAttr, TarRealHurtOfTemAttr, RealCureDps, TargetsNum1, TemporaryAttr, RealHurtOfTemAttr2, TarRealHurtOfTemAttr2, IgnoreShield, Params, ActiveOrPassive),

                            Hurt0_0_3 = temp_be_hurt(APos, TPos, Hurt0_0_2),

                            %% todo 维纳斯均衡护盾计算(这里处理伤害减免)
                            Hurt0_0_1 = combat_buff:calc_anti_and_reduction(TPos, Hurt0_0_3),

                            %% 真实附加值 不受伤害加深/减免/属性的影响 todo 2019.7.17修改为神器只会产生固定伤害和精炼伤害
                            Hurt0_0 = case combat_util:is_hallows(APos) of
                                true -> list_util:keyfind(extra2, Params, 0) + combat_dict:get_hallow_refine_dps(APos);
                                _ -> list_util:keyfind(extra2, Params, 0) + Hurt0_0_1
                            end,

                            Hurt0_1 = recalc_hurt_when_be_crit(TPos, Hurt0_0),
                            ?COMBAT_INFO("recalc hurt when be crit ~w,~w,~w",[TPos, Hurt0_0, Hurt0_1]),

                            %% 处理波动
                            Hurt0_2 = dynamic_hurt(TemporaryAttr, Hurt0_1),

                            %% 处理援护
                            AidInfo = combat_dict:take_aid_info(TPos),
                            AidBuffs = combat_buff:list_buff_result_type(aid, combat_dict:object(TPos)),
                            {Hurt0_3, {AidPos, AidHpChanged, IsAidDead}, AiBuffPlays, AiDeadLists, AidReduceHurt} = process_aid(OrderId, APos, TPos, AidBuffs ++ AidInfo, Hurt0_2, ActiveOrPassive),


                            %% 攻击会打醒睡眠
                            SleepBuffPlay = combat_buff:attack_buff(APos, TPos),

                            %% 伤害前判断耐性
                            HurtT = hurt_after_patience(TPos, Hurt0_3),
                            ?COMBAT_INFO("hurt after patience ~w,~w",[Hurt0_3, HurtT]),

                            %% @todo 辛西亚印记技能处理
                            {DamageMarkBuffPlay, DamageMarkReduceHurts} = combat_buff:calc_damage_mark_atk(TPos),

                            %% 计算额外伤害(感电)
                            AntiHurtBuffPlays2 = combat_buff:calc_other_atk(TPos),

                            %% 计算圣光结界伤害分摊效果
                            {Hurt, EnchantmentBuffPlays, EnchantDeadLists} = combat_buff:calc_enchantment(TPos, APos, HurtT),

                            CritStampBuffPlays = case IsCrit == ?true of
                                true when APos < 30 -> combat_buff:effect_crit_stamp(TPos);
                                _ -> []
                            end,

                            %% 扣血
                            IsDead = deduct_hp(TPos, Hurt),
                            %% 计算反伤
                            {AntiHurtBuffPlays, IsADead} = combat_buff:calc_anti_hurt(TPos, APos, Hurt, Hurt0_0_2),

                            %% 统计a方反伤致死次数
                            case combat_target:is_a(TPos) andalso IsADead of
                                true -> combat_dict:acc_anti_kill_count();
                                _ -> combat_dict:acc_b_anti_kill_count()
                            end,
                            %% 统计a方神器击杀次数
                            case IsDead of
                                true when APos == ?A_GROUP_HALLOWS_POS -> combat_dict:acc_halo_kill_count();
                                true when APos == ?B_GROUP_HALLOWS_POS  -> combat_dict:acc_b_halo_kill_count();
                                true when APos == ?A_GROUP_SPRITE_POS -> combat_dict:acc_a_sprite_kill_count();
                                _ -> ok
                            end,

                            %% 伤害统计
                            combat_statistics:add_hurt(APos, TPos, Hurt),

                            %% 伤害里面加buff
                            {IsEffectHit, BuffToAdd, AgainstResult} = case IsBlinding of
                                                                          false ->
                                                                              %% 致盲不能上buff
                                                                              add_buff_when_hurt(APos, TPos, EffectData, SkillId);
                                                                          _ -> {?true, [], []}
                                                                      end,

                            %% 记录剩余血量千分比，用于触发被动用
                            combat_dict:save_hp_per_after_hurt({TPos, hp_per(TPos)}),

                            ?COMBAT_INFO("process effect  ~w attack ~w effect ~w create hurt: ~w, hp_max ~w, hp ~w, is_dead ~w is_crit ~w temporary_attr ~w",[APos, TPos, EffectBid, Hurt, hp_max(TPos), hp(TPos), IsDead, IsCrit, TemporaryAttr]),
                            CampRestrain = util:if_true(combat_halo_data:get_camp_type_dam({camp_type(AO), camp_type(TO)}) > 0, 1, 0),

                            CacheBuffs = combat_dict:pop_buff_play_cache(),

                            OtherMaps = #{is_crit => IsCrit,
                                is_hit => IsEffectHit,
                                hp_changed => -Hurt,
                                is_dead => util:atom_to_int(IsDead),
                                buff_list => BuffPlays ++ AntiHurtBuffPlays ++ BuffToAdd ++ SleepBuffPlay ++ AntiHurtBuffPlays2 ++ EnchantmentBuffPlays ++ AiBuffPlays ++ DamageMarkBuffPlay ++ CritStampBuffPlays ++ CacheBuffs,
                                is_blind => util:atom_to_int(IsBlinding),
                                aid_actor => AidPos,
                                actor_hp_changed => AidHpChanged,
                                actor_is_dead => IsAidDead,
                                camp_restrain => CampRestrain
                            },
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps),
                            case BuffAbsorbHurt > 0 of
                                true -> save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_BUFF_ABSORB_HURT, BuffAbsorbHurt}]});
                                _ -> pass
                            end,
                            case DamageMarkReduceHurts =/= [] of
                                true ->
                                    [save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_BUFF_ABSORB_HURT, DamageMarkReduceHurt}]})|| DamageMarkReduceHurt <- DamageMarkReduceHurts];
                                _ -> pass
                            end,
                            case AidReduceHurt =/= [] of
                                true ->
                                    [save_sub_effect_play(OrderId, SkillId, AidPosT, AidPosT, EffectBid, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_BUFF_ABSORB_HURT, DamageMarkReduceHurt}]})|| {AidPosT, DamageMarkReduceHurt} <- AidReduceHurt];
                                _ -> pass
                            end,

                            %% 临时加属性的播报
                            [save_effect_play(TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap)||
                                {TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap} <- combat_dict:temporary_effect_play()],

                            DeadList1 = util:if_true(IsDead, [{TPos, APos}], []),
                            DeadList2 = lists:usort(util:if_true(IsADead, [{APos, TPos} | DeadList1], DeadList1) ++ EnchantDeadLists ++ AiDeadLists),

                            %% TPos在这次技能中收到的总的伤害
                            OldHurt = combat_dict:hurt_of_skill(TPos),
                            combat_dict:save_hurt_of_skill(TPos, OldHurt + Hurt),
                            combat_dict:save_be_hurt_of_effect(TPos, Hurt),
                            case ActiveOrPassive =:= by_active of
                                true ->
                                    trigger_passive_effect(APos, TPos, when_hurt_more_than, SkillId, EffectBid, OldHurt + Hurt),

                                    combat_util:trigger_passive_skill(TPos, APos, when_be_hurt),
                                    combat_util:trigger_passive_skill(APos, TPos, when_after_hurt),

                                    case list_util:keyfind(del_all_group_buff, Params, []) of
                                        DelAllGroupBuff = [_ | _] ->
                                            combat_dict:save_del_all_group_buff({OrderId, SkillId, APos, APos, EffectBid, DelAllGroupBuff});
                                        _ -> skip
                                    end,

                                    case combat_dict:get_round_var({when_after_hurt_once, APos}, 0) of
                                        0 ->
                                            combat_dict:acc_round_var({when_after_hurt_once, APos}, 1),
                                            combat_util:trigger_passive_skill(APos, TPos, when_after_hurt_once);
                                        _ -> skip
                                    end;
                                _ -> skip
                            end,
                            combat_dict:del_other_num_hurt_per(),

                            %% TODO: 有可能不用判断 by_active
                            case ActiveOrPassive =:= by_active andalso IsCrit =:= ?true of
                                true ->
%%                                    combat_util:trigger_passive_skill(TPos, APos, after_be_crit),
                                    CritHurt = combat_dict:last_crit_hurt_value(),
                                    combat_dict:save_last_crit_hurt(CritHurt + HurtT),
                                    [{is_crit, [TPos]}, {be_hurt, HurtT}, {is_dead, DeadList2} | AgainstResult];
                                _ ->
                                    [{be_hurt, HurtT}, {is_dead, DeadList2} | AgainstResult]
                            end
                    end
            end;
        false ->
            case combat_target:is_a(TPos) of
                true -> combat_dict:acc_a_dodge_count();
                _ -> combat_dict:acc_b_dodge_count()
            end,
            combat_dict:del_other_num_hurt_per(),
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{is_hit => ?false}),
            0
    end;
do_process_effect(APos, TPos, EffectData = #effect_data{effect_type = EffectType, bid = EffectBid, hit_type = HitType, base_hit = BaseHitRate, extra_param = ExtraParam} = EffectData, OrderId, ActiveOrPassive, SkillId, AccEffect) ->
    AO = combat_dict:object(APos),
    TO = combat_dict:object(TPos),
    %% 所有效果算命中
    RealHit = base_hit_by_buff(EffectData, AO, TO, BaseHitRate, SkillId, HitType),
    ?COMBAT_INFO("base hit after partner grow ~w,~w,~w, ~w => ~w effect_type=~w hit_type=~w",[APos, TPos, EffectBid, BaseHitRate, RealHit, EffectType, HitType]),
    NewHitType = case lists:keyfind(skill_hit_magic_only, 1, ExtraParam) of
                     {skill_hit_magic_only, true} -> skill_hit_magic_only;
                     _ -> HitType
                 end,
    case is_effect_hit(AO, TO, RealHit, NewHitType) of
        true ->
            do_process_effect_(AO, TO, EffectData, OrderId, ActiveOrPassive, SkillId, AccEffect);
        false ->
            0;
        {false, against} ->
            ?COMBAT_INFO("save sub effect ~w,~w,~w",[APos, TPos, EffectBid]),
            %% 特殊处理驱散效果的抵抗
            case is_trigger_against(EffectType, TO) of
                true ->
                    save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{is_hit => ?false}),
                    %% 抵抗了, 触发被动
                    [{is_against_effect, [{TPos, APos}]}];
                false ->
                    0
            end
    end.


%% 是否触发了抵抗
is_trigger_against(reduce_buff, TO) ->
    combat_buff:has_positive_buff(TO);
is_trigger_against(temporary_add_attr, _TO) ->
    false;
is_trigger_against(_, _) ->
    true.

dynamic_hurt(TemporaryAttr, Hurt) ->
    case lists:keyfind(per_min, 1, TemporaryAttr) of
        false -> Hurt;
        {per_min, PerMin} ->
            case lists:keyfind(per_max, 1, TemporaryAttr) of
                false -> Hurt;
                {per_max, PerMax} ->
                    Per = util:rand(PerMin, PerMax),
                    trunc(Hurt * Per / ?BASE_DATA)
            end
    end.

recalc_hurt_when_be_crit(TPos, Hurt) ->
    EffectResult = combat_util:trigger_passive_skill(TPos, when_be_crit),
    case list_util:keyfind(temporary_attr, EffectResult) of
        undefined -> Hurt;
        Temporary ->
            case list_util:keyfind(reduce_hurt, Temporary) of
                undefined -> Hurt;
                ReduceHurt ->
                    Hurt * (max(0, ?BASE_DATA - ReduceHurt)) div 1000
            end
    end.


%% 受耐性影响后的伤害值
hurt_after_patience(TPos, Hurt) ->
    Result = combat_util:trigger_passive_skill(TPos, before_be_hurt),
    ?COMBAT_INFO("hurt after patience result ~w",[Result]),
    case lists:keyfind(max_hurt, 1, Result) of
        false -> Hurt;
        {max_hurt, V} -> min(V, Hurt)
    end.

%% 有灵魂印记的单位死亡时会给施法者加Buff
add_buff_when_dead(TPos, SkillId, EffectBid) ->
    AllList = combat_dict:pop_add_buff_when_dead(),
    OrderId = combat_dict:effect_order(),
    ?COMBAT_INFO("add_buff_when_dead tpos=~w skillid=~w effectbid=~w alllist=~w", [TPos, SkillId, EffectBid, AllList]),
    Fun = fun({TPosT, Actor, BuffId}, Acc) ->
        case TPosT == TPos of
            true ->
                BuffPlays = combat_buff:add_buff_list(Actor, Actor, BuffId),
                save_buff_play(OrderId, SkillId, Actor, Actor, EffectBid, BuffPlays, true),
                Acc;
            _ ->
                Acc
        end
    end,
    lists:foldl(Fun, [], AllList).

save_add_buff_when_dead(#fight_object{buff_list = BuffList, pos = Pos}) ->
    Fun2 = fun(#combat_buff{actor = Actor, buff_result = BuffResult}, Acc) ->
        case lists:keyfind(add_buff_when_dead, 1, BuffResult) of
            {_, BuffId} ->
                case combat_util:is_dead(Actor) of
                    true ->
                        Acc;
                    _ ->
                        lists:usort([{Pos, Actor, BuffId}|Acc])
                end;
            _ ->
                Acc
        end
    end,
    AddList = lists:foldl(Fun2, [], BuffList),
    combat_dict:save_add_buff_when_dead(AddList).

trigger_passive_effect(APos, TPos, Condition, SkillId, EffectBid) ->
    trigger_passive_effect(APos, TPos, Condition, SkillId, EffectBid, none).

trigger_passive_effect(APos, TPos, Condition, SkillId, EffectBid, Param) ->
    #fight_object{passive_effects_of_skill = PassiveEffect}  = combat_dict:object(APos),
    EffectsTrigger = lists:filter(fun(E) -> fit_passive_effect_condition(APos, TPos, E, Condition, EffectBid, Param) end, PassiveEffect),
    lists:flatten([process_skill_effect(APos, TPos, Effect, by_passive, is_triggered, SkillId) || Effect <- EffectsTrigger]).

fit_passive_effect_condition(APos, TPos, #effect_data{passive_effect = Condition, condition_param = ConditionParam, bid = EffectBid1}, Condition, EffectBid, Param) when EffectBid =/= EffectBid1 ->
    check_condition_param(APos, TPos, Condition, ConditionParam, Param);
fit_passive_effect_condition(_, _, _EffectData, _Condition, _EffectBid, _Param) ->
    false.

check_condition_param(_APos, TPos, when_hurt_more_than, Need, Hurt) ->
    case combat_dict:is_trigger_when_hurt_more_than(TPos) of
        true -> false;
        false ->
            NeedHp = hp_max(TPos) * Need div ?BASE_DATA,
            case Hurt >= NeedHp of
                true ->
                    combat_dict:save_trigger_when_hurt_more_than(TPos),
                    true;
                false -> false
            end
    end;
check_condition_param(_, _, _, _Need, _Hurt) -> true.


base_hit_by_buff(#effect_data{bid = EffectBid, extra_param = ExtraParam}, AO, TO, BaseHitRate, SkillId, HitType) ->
    ActorPos = AO#fight_object.pos,
    TPos = TO#fight_object.pos,
    BaseHitRate1 = 
    case lists:keyfind(base_hit_by_buff, 1, ExtraParam) of
        false -> 
            case lists:keyfind(base_hit_by_round_skill, 1, ExtraParam) of
                {_, L} ->
                    list_util:keyfind(combat_dict:round_use_skill_count(ActorPos, SkillId), L, BaseHitRate);
                _ -> BaseHitRate
            end;
        {_, control_per} ->
            ?COMBAT_INFO("skill=~w base_hit=~w per=~w", [SkillId, BaseHitRate, combat_dict:get_round_var({control_per, ActorPos}, 0)]),
            case combat_dict:get_round_var({control_per, ActorPos}, 0) of 
                0 -> BaseHitRate;
                Per -> round(BaseHitRate * Per / 1000) 
            end;
        {_, BuffGroup, Change} ->
            case combat_buff:has_buff_by_group(TO, BuffGroup) of
                true -> BaseHitRate + Change;
                false -> BaseHitRate
            end
    end,
    BaseHitRate2 = 
    case HitType of 
        normal_hit -> BaseHitRate1;
        attr_hit ->
            case combat_target:is_ally(ActorPos, TPos) of 
                true -> BaseHitRate1 + effect_hit(AO); %% 友方不计算效果抵抗
                _ -> BaseHitRate1 + effect_hit(AO) - effect_dodge(TO)
            end; 
        _ -> BaseHitRate1
    end,
    BaseHitRate3 = 
    case lists:keyfind(add_hit_by_skill, 1, ExtraParam) of
        {add_hit_by_skill, SkillGroup} ->
            case lists:keyfind(SkillGroup, #skill_data.group, AO#fight_object.passive_skills) of
                #skill_data{effect_list = [EffBid1]} ->
                    #effect_data{extra_param = ExtraParam1} = skill_data:get_effect(EffBid1),
                    case lists:keyfind(buff_negative, 1, ExtraParam1) of 
                        {buff_negative, AddHit1} ->
                            BaseHitRate2 + AddHit1;
                        _ ->
                            BaseHitRate2 
                    end;
                _ ->
                    BaseHitRate2 
            end;
        _ ->
            BaseHitRate2 
    end,
    BaseHitRate4 = 
    case lists:keyfind(speed_compare_addhit, 1, ExtraParam) of
        {speed_compare_addhit, {Op, SpeedAddHit}} ->
            case compare_val(speed(AO), speed(TO), Op) of
                true -> BaseHitRate3 + SpeedAddHit;
                _ -> BaseHitRate3 
            end;
        _-> BaseHitRate3 
    end,
    ?COMBAT_INFO("base_hit_by_buff_skill=~w base_hit=~w extra_param=~w hit_type=~w", [SkillId, {BaseHitRate, BaseHitRate1, BaseHitRate2, BaseHitRate3}, ExtraParam, HitType]),
    case lists:keyfind(add_buff_target_hit, 1, ExtraParam) of
        {add_buff_target_hit, DecL} ->
            N = min(combat_dict:get_round_var({ActorPos, SkillId, EffectBid}, 0), length(DecL)),
            ?COMBAT_INFO("~w base_hit_by_buff===skillid=~w, n=~w, decl=~w", [ActorPos, SkillId, N, DecL]),
            round(list_util:keyfind(N, DecL, 1000) * BaseHitRate4 / 1000);
        _ -> BaseHitRate4
    end.

target_num_by_buff(ExtraParam, TO, BaseNum) ->
    case lists:keyfind(target_num_by_buff, 1, ExtraParam) of
        false -> BaseNum;
        {_, BuffGroup, Change, Per} ->
            case combat_buff:has_buff_by_group(TO, BuffGroup) of
                true ->
                    combat_dict:save_other_num_hurt_per({0, Change, Per}),
                    BaseNum + Change;
                false -> BaseNum
            end
    end.

%% @doc 在伤害效果里面加buff

add_buff_when_hurt(APos, TPos, EffectData = #effect_data{bid = EffectBid, base_hit = BaseHitRate, extra_param = ExtraParam, effect_param = EffectParam, hit_type = HitType}, SkillId) ->
    SelfBuffList = list_util:keyfind(self_buff, EffectParam, []),
    BuffList = list_util:keyfind(buff, EffectParam, []),
    case {BuffList, SelfBuffList} of
        {[], []} -> {?true, [], []};
        _ ->
            AO = combat_dict:object(APos),
            TO = combat_dict:object(TPos),
            case combat_util:is_dead(TO) of
                true -> {?false, [], []};
                false ->
                    %% 所有效果算命中
                    RealHit = base_hit_by_buff(EffectData, AO, TO, BaseHitRate, SkillId, HitType),
                    ?COMBAT_INFO("~w to ~w add_buff_when_hurt skill_id=~w effect_bid=~w base_hit=~w real_hit=~w", [APos, TPos, SkillId, EffectBid, BaseHitRate, RealHit]),
                    NewHitType = case lists:keyfind(skill_hit_magic_only, 1, ExtraParam) of
                                     {skill_hit_magic_only, true} -> skill_hit_magic_only;
                                     _ -> HitType
                                 end,
                    case is_effect_hit(AO, TO, RealHit, NewHitType) of
                        true ->
                            case combat_buff:has_control_buff(BuffList ++ SelfBuffList) of
                                true ->
                                    [combat_util:trigger_passive_skill(AllyPos, when_ally_be_control)
                                        || AllyPos <- combat_target:other_ally(TPos)];
                                false ->
                                    pass
                            end,
                            check_buff_positive_effect(AO, BuffList ++ SelfBuffList),
                            BuffPlays = combat_buff:add_buff_list(APos, TPos, BuffList) ++ combat_buff:add_buff_list(APos, APos, SelfBuffList),
                            case BuffPlays of 
                                [_ | _] -> combat_dict:acc_round_var({APos, SkillId, EffectBid}, 1);
                                _ -> pass 
                            end,
                            case combat_buff:has_control_buff(BuffList) of
                                true ->
                                    {?true, BuffPlays, [{when_self_be_control, TPos}]};
                                false ->
                                    {?true, BuffPlays,[]}
                            end;
                        false ->
                            {?true, [], []};
                        {false, against} ->
                            {?false, [], [{is_against_effect, [{TPos, APos}]}]}
                    end
            end
    end.


%% 加buff 和 减buff的播报都放到上一个effect_play里面去
%%................... 处理各种effect
%% 加buff
do_process_effect_(AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos},
    #effect_data{effect_type = add_buff, bid = EffectBid, effect_param = Params, extra_param = ExtraParam}, OrderId, ActiveOrPassive, SkillId, _AccEffect) ->
    BuffList1_1 = list_util:keyfind(buff, Params, []),
    BuffList1_2 = get_buff_by_camp_type(APos, TO, Params),

    BuffList = BuffList1_1 ++ BuffList1_2,
    SelfBuffList = list_util:keyfind(self_buff, Params, []),
    TargetToSelfBuffList = list_util:keyfind(target_to_self_buff, Params, []),
    case BuffList =:= [] andalso SelfBuffList =:= [] andalso TargetToSelfBuffList =:= [] of
        true ->
            ?DEBUG("process_effect add buff error ~w ,~w",[EffectBid, Params]),
            ok;
        _ ->
            check_buff_positive_effect(AO, BuffList ++ SelfBuffList ++ TargetToSelfBuffList),
            BuffPlays = combat_buff:add_buff_list(APos, TPos, BuffList) ++ combat_buff:add_buff_list(APos, APos, SelfBuffList) ++ combat_buff:add_buff_list(TPos, APos, TargetToSelfBuffList),
            ?COMBAT_INFO("process effect add buff ~w,~w buff:~w self_buff:~w target_to_self_buff:~w buff_plays:~w",[APos, TPos, BuffList, SelfBuffList, TargetToSelfBuffList, BuffPlays]),
            case ActiveOrPassive =:= by_active andalso combat_buff:has_control_buff(BuffList ++ SelfBuffList) of
                true ->
                    [combat_util:trigger_passive_skill(AllyPos, when_ally_be_control)
                        || AllyPos <- combat_target:other_ally(TPos)];
                false ->
                    pass
            end,
            case BuffPlays of 
                [_ | _] -> combat_dict:acc_round_var({APos, SkillId, EffectBid}, 1);
                _ -> pass 
            end,

            case lists:member(28201, BuffList) of
                true when APos == ?A_GROUP_HALLOWS_POS -> combat_dict:save_a_halo_dizzy_num(1);
                true when APos == ?B_GROUP_HALLOWS_POS -> combat_dict:save_b_halo_dizzy_num(1);
                _ -> skip
            end,
            TPos1 = util:if_true(BuffList =:= [] andalso TargetToSelfBuffList =:= [], APos, TPos),

            case lists:keyfind(make_eff_play, 1, ExtraParam) of 
                {make_eff_play, merge} ->
                    combat_dict:push_buff_play_cache(BuffPlays);
                {make_eff_play, {PreEffectBid}} ->
                    save_effect_play(OrderId, SkillId, APos, TPos, PreEffectBid, #{buff_list => []}),
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                {make_eff_play, _} ->
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                _ ->
                    case get(combat_effect_add_buff_type) of
                        when_hurt ->
                            combat_dict:save_temporary_effect_play({OrderId, SkillId, APos, TPos1, EffectBid, #{buff_list => BuffPlays}});
                        _ ->
                            save_buff_play(OrderId, SkillId, APos, TPos1, EffectBid, BuffPlays)
                    end
            end,
            case combat_buff:has_control_buff(BuffList) of
                true ->
                    [{when_self_be_control, TPos}];
%%                    combat_util:trigger_passive_skill(TPos, when_self_be_control);
                false ->
                    pass
            end
%%%%            combat_dict:save_temporary_effect_play({OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays}})
%%            save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays)
    end;
%% 减buff/驱散buff
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp = Hp, buff_list = _BuffList},
    #effect_data{effect_type = reduce_buff, bid = EffectBid, effect_param = Params}, OrderId, ActiveOrPassive, SkillId, _AccEffect) when Hp > 0->
    case Params of
        [{bid, BuffGroup}] ->       %% 驱散指定id的buff
            case combat_buff:reduce_buff_by_group(TO, BuffGroup) of
                [] -> pass;
                BuffPlays ->
                    ?COMBAT_INFO("reduce buff ~w ~w,~w, ~w",[ActiveOrPassive, EffectBid, BuffGroup, BuffPlays]),
                    case ActiveOrPassive of
                        by_active ->
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                        by_passive ->
                            save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays)
                            %% save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{})
                    end
            end;
        [{buff_group, BuffGroup}] ->     %% 移除所有指定组id的buff（狼王怒气清除专用, 要确保物连的触发时怒气不变, 在这里不清楚，物连触发后再清楚）
            combat_dict:save_del_all_group_buff({OrderId, SkillId, APos, TPos, EffectBid, BuffGroup});
%%            ?COMBAT_INFO("reduce buff ~w,~w",[EffectBid, BuffGroup]),
%%            case combat_buff:reduce_buff_by_group_all(TO, BuffGroup) of
%%                [] -> pass;
%%                BuffPlays ->
%%                    ?COMBAT_INFO("reduce buff ~w ~w,~w, ~w",[ActiveOrPassive, EffectBid, BuffGroup, BuffPlays]),
%%                    case ActiveOrPassive of
%%                        by_active ->
%%                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
%%                        by_passive ->
%%                            save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays)
%%                        %% save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{})
%%                    end
%%            end;
        [{impute_buff_style, Num, BuffStyle}] ->     %% 移除所有指定组id的buff（狼王怒气清除专用, 要确保物连的触发时怒气不变, 在这里不清楚，物连触发后再清楚）
            case combat_buff:reduce_impute_buff(TO, BuffStyle, Num) of
                {ImputeBuffs, BuffPlays = [_ | _]} ->
                    ?COMBAT_INFO("reduce buff ~w ~w,~w, ~w ~w",[ActiveOrPassive, EffectBid, BuffStyle, Num, BuffPlays]),
                    combat_dict:save_impute_buff_list(TPos, ImputeBuffs),
                    trigger_passive_effect(APos, TPos, when_before_impute, SkillId, EffectBid),
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                _ ->
                    pass
            end;
        [{BuffStyle, Num}] ->     %% 驱散 1 增益  2 减益 3 控制 支持填多个
            ?COMBAT_INFO("reduce buff ~w,~w, ~w",[EffectBid, BuffStyle, Num]),
            case combat_buff:reduce_buff(TO, BuffStyle, Num) of
                [] -> pass;
                BuffPlays ->
                    ?COMBAT_INFO("reduce buff ~w ~w,~w, ~w ~w",[ActiveOrPassive, EffectBid, BuffStyle, Num, BuffPlays]),
                    %% 保存清了多少个buff
                    combat_dict:save_reduce_buff_num(TPos, length(BuffPlays)),
                    combat_dict:save_reduce_buff_list(TPos, [BuffBid || #buff_play{buff_bid = BuffBid} <- BuffPlays]),
                    case ActiveOrPassive of
                        by_active ->
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                        by_passive ->
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays})
                            %% save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays)
                            %% save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{})
                    end
            end;
        _ ->
            ?ERR("process_effect reduce buff error ~w ",[EffectBid])
    end;
%% 夺取目标的增益buff给自己
do_process_effect_(AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos},
    #effect_data{effect_type = fetch_buff, bid = EffectBid, effect_param = Params}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    case list_util:keyfind(num, Params, 0) of
        Num when is_integer(Num) andalso Num > 0 ->
            ?COMBAT_INFO("process effect fetch buff ~w,~w",[APos, TPos]),
            BuffPlays = combat_buff:fetch_buff(AO, TO, Num),
            save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays);
        _ ->
            ?ERR("process_effect fetch buff error ~w ,~w",[EffectBid, Params])
    end;
%% 嫁祸 将队友的负面buff转移给敌方
do_process_effect_(_AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos},
    #effect_data{effect_type = add_impute_buff, bid = EffectBid, effect_param = _Params}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    case combat_dict:impute_buff_list() of
%%        L = [{Pos, ImputeBuffs = [_ | _]} | _] ->
        L = [_ | _] ->
            ?COMBAT_INFO("process effect fetch buff ~w,~w",[APos, TPos]),
            BuffPlays = lists:flatten([combat_buff:impute_buff(Pos, TO, ImputeBuffs)|| {Pos, ImputeBuffs} <- L, ImputeBuffs =/= []]),
            case BuffPlays of
                [_|_] ->
%%                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                    save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays);
                _ -> ok
            end;
        _ ->
            ok
    end;
%% 将目标的N个增益buff转换为指定buff
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos},
    #effect_data{effect_type = convert_buff, bid = EffectBid, effect_param = Params}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    case lists:keyfind(convert_info, 1, Params) of
        {_, BuffStyles, {MinNum, MaxNum}, ToBuffId} ->
            NumT = util:rand(MinNum, MaxNum),
            ReduceBuffPlays = combat_buff:reduce_buff(TO, BuffStyles, NumT),
            Fun = fun(#buff_play{buff_bid = BuffBid}, {Acc1, Acc2}) ->
                case skill_data:get_buff(BuffBid) of
                    #combat_buff_data{join_type = use_by_pro, group = Group} = _BuffData ->
                        case lists:member(Group, Acc2) of
                            true ->
                                {Acc1, Acc2};
                            _ ->
                                {Acc1 + 1, [Group | Acc2]}
                        end;
                    _ ->
                        {Acc1 + 1, Acc2}
                end
            end,
            {Num, _} = lists:foldl(Fun, {0, []}, ReduceBuffPlays),
            case Num > 0 of
                true ->
                    AddBuffPlays = combat_buff:add_buff_list(APos, TPos, lists:duplicate(Num, ToBuffId)),
                    ?COMBAT_INFO("convert_buff effect: Apos:~w, TPos:~w, NumT:~w,Num:~w",[APos, TPos, NumT, Num]),
                    combat_dict:save_temporary_effect_play({OrderId, SkillId, TPos, APos, EffectBid, #{id_dead => ?false, buff_list => ReduceBuffPlays ++ AddBuffPlays}});
                _ ->
                    ok
            end;
%%            save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, ReduceBuffPlays ++ AddBuffPlays);
        _ ->
            ?ERR("process_effect fetch buff error ~w ,~w",[EffectBid, Params])
    end;
%% 改变一个技能的cd, 如果指定了某个技能，则对那个技能生效，如果没有，则随机
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp = Hp},
    #effect_data{bid = EffectBid, effect_type = change_skill_cd, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) when Hp > 0 ->
    case list_util:keyfind(cd, Param) of
        undefined ->
            ?ERR("change skill cd error ~w",[EffectBid]),
            [];
        Cd ->
            %% 判断是否免疫减CD
            case Cd > 0 andalso combat_buff:check_immune(TO, change_skill_cd) of
                true -> ok;
                false ->
                    SkillGroupId = case list_util:keyfind(skill_id, Param) of
                                       undefined ->
                                           combat_util:random_one_active_skill(TO);
                                       Id -> Id
                                   end,
                    case SkillGroupId of
                        0 -> pass;
                        _ ->
                            ?COMBAT_INFO("change skill cd ~w,~w,~w",[TPos, SkillGroupId, Cd]),
                            combat_util:change_skill_cd(TO, SkillGroupId, Cd),
                            combat_util:skill_cd_changed_notify(TPos),
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid)
                    end
            end
    end;
%% 使用技能, 使用技能的目标类型是敌方 1
do_process_effect_(#fight_object{pos = APos, hp = Hp} = AO, #fight_object{pos = TPos},
    #effect_data{bid = EffectBid, effect_type = use_skill, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) when Hp > 0->
    MaxTriggerCount = list_util:keyfind(max_trigger_count, Param, 1),
    DefDizzy = list_util:keyfind(def_dizzy, Param, 0),
    ?COMBAT_INFO("process effect use_skill ~w, ~w ,~w, ~w",[APos, TPos, Param, SkillId]),
    case (combat_buff:has_dizzy(AO) andalso DefDizzy =:= 0) orelse combat_buff:has_sleep(AO) orelse is_use_skill_limit(APos, TPos, SkillId, MaxTriggerCount) of
        true -> 
            ?COMBAT_INFO("process effect use_skill 技能使用限制 ~w, ~w ,~w ~w",[APos, TPos, combat_buff:has_dizzy(AO), combat_buff:has_sleep(AO)]),
            ok;
        false ->
            %% 判断APos是否已经使用了技能，不同时触发使用技能
            case combat_dict:is_use_skill_when_trigger(APos) of
                true -> 
                    ?COMBAT_INFO("process effect use_skill 不同时触发 ~w, ~w ,~w",[APos, TPos, Param]),
                    ok;
                false ->
                    Per = list_util:keyfind(per, Param, 1000),
                    CurtPer = list_util:keyfind(cure_per, Param, 1000),
                    ControlPer = list_util:keyfind(control_per, Param, 0),
                    case list_util:keyfind(skill_id, Param) of
                        undefined ->
                            ?ERR("process effect use skill id error ~w",[EffectBid]),
                            [];
                        0 ->
                            case list_util:keyfind(eff_play, Param, undefined) of
                                sub_effect ->
                                    save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{}),
                                    [save_sub_effect_play(TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap)||
                                        {TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap} <- combat_dict:temporary_effect_play()];
                                _ ->
                                    save_effect_play(OrderId, SkillId, APos, APos, EffectBid)
                            end,
                            NormalSkillId = combat_util:normal_skill_id(AO),
                            ?COMBAT_INFO("process effect use_skill ~w, ~w ,~w",[APos, TPos, NormalSkillId]),
                            combat_dict:save_use_skill_when_trigger(APos, TPos, NormalSkillId, SkillId, #{per => Per, control_per => ControlPer, cure_per => CurtPer});
                        SkillGroupId ->
                            case combat_util:skill_id_of_group(AO, SkillGroupId) of
                                error -> 
                                    ?COMBAT_INFO("process effect use_skill not_find_skill_group ~w, ~w ,~w",[APos, TPos, SkillGroupId]),
                                    pass;
                                UsedSkillId ->
                                    case list_util:keyfind(eff_play, Param, undefined) of
                                        sub_effect ->
                                            save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{}),
                                            [save_sub_effect_play(TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap)||
                                                {TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap} <- combat_dict:temporary_effect_play()];
                                        _ ->
                                            save_effect_play(OrderId, SkillId, APos, APos, EffectBid)
                                    end,
                                    %% 这个技能不会算cd
                                    ?COMBAT_INFO("process effect use_skill ~w, ~w ,~w",[APos, TPos, UsedSkillId]),
                                    combat_dict:save_use_skill_when_trigger(APos, TPos, UsedSkillId, SkillId, #{per => Per, control_per => ControlPer, cure_per => CurtPer})
                            end
                    end
            end
    end;
%% 连击
do_process_effect_(AO = #fight_object{pos = APos}, #fight_object{pos = TPos},
    #effect_data{bid = EffectBid, effect_type = continue_attack, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    DefDizzy = list_util:keyfind(def_dizzy, Param, 0),
    case (combat_buff:has_dizzy(AO) andalso DefDizzy =/= 1) orelse combat_buff:has_sleep(AO) of
        true -> ok;
        false ->
            %% 判断APos是否已经使用了技能，不同时触发使用技能
            case combat_dict:is_use_skill_when_trigger(APos) of
                true -> 
                    ?COMBAT_INFO("process effect use_skill 不同时触发 ~w, ~w ,~w",[APos, TPos, Param]),
                    ok;
                false ->
                    case combat_dict:continue_attack_skill() of
                        0 -> pass;
                        {TPos0, ContinueSkillId} ->
                            Per = list_util:keyfind(per, Param, 1000),
                            CurtPer = list_util:keyfind(cure_per, Param, 1000),
                            ControlPer = list_util:keyfind(control_per, Param, 0),
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid),
                            NewTPos = 
                            case combat_util:is_dead(TPos0) of 
                                true ->
                                    ?COMBAT_INFO("continue_attack_skill== ~w pk ~w skill=~w", [APos, TPos0, ContinueSkillId]),
                                    case combat_target:select_skill_target(APos, ContinueSkillId) of
                                        0 -> TPos0;
                                        TPos1 -> TPos1 
                                    end;
                                _ -> TPos0
                            end,
                            ?COMBAT_INFO("continue_attack_skill== ~w pk ~w skill=~w new_pos=~w", [APos, TPos0, ContinueSkillId, NewTPos]),
                            combat_dict:save_use_skill_when_trigger(APos, NewTPos, ContinueSkillId, 0, #{per => Per, control_per => ControlPer, cure_per => CurtPer})
                            %% combat_util:use_active_skill(APos, TPos, ContinueSkillId, is_triggered, Per)
                    end
            end
    end;
%% 吸血
do_process_effect_(AO = #fight_object{pos = APos, hp_max = HpMax}, _TO,
    #effect_data{bid = EffectBid, effect_type = absort_hp, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    case combat_util:is_dead(AO) of
        true -> pass;
        _ ->
            case list_util:keyfind(hurt, Param) of
                undefined ->
                    case list_util:keyfind(target_hp_max, Param) of
                        undefined ->
                            pass;
                        Val ->
                            HpAdd = trunc(HpMax * Val / ?BASE_DATA),
                            ?COMBAT_INFO("process effect ~w absort_hp hp:~w",[APos, HpAdd]),
                            add_hp(AO, HpAdd),
                            save_sub_effect_play(OrderId, SkillId, APos, APos, EffectBid, #{hp_changed => HpAdd})
                    end;
                Val ->
                    case combat_dict:last_hurt_value() of
                        0 -> pass;
                        Hurt ->
                            HpAdd0 = trunc(Hurt * Val / ?BASE_DATA),
                            HpAdd = max(0, trunc(HpAdd0 * (1 + to_percentage(be_cure(AO))))),
                            ?COMBAT_INFO("process effect ~w absort_hp hp:~w",[APos, HpAdd]),
                            add_hp(AO, HpAdd),
                            save_sub_effect_play(OrderId, SkillId, APos, APos, EffectBid, #{hp_changed => HpAdd})
                    end
            end
    end;
%% 换效果id
do_process_effect_(_AO, _TO,
    #effect_data{bid = _EffectBid, effect_type = change_effect_id}, _OrderId, _ActiveOrPassive, _SkillId, _AccEffect) ->
    %% 这个在 pre_process 那处理了
    ok;
%% 改变行动条
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp = Hp},
    #effect_data{bid = EffectBid, effect_type = change_distance, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) when Hp > 0 ->
    {TO1, Per} = change_distance(TO, Param),
    %% 判断是否免疫打条
    case Per < 0 andalso combat_buff:check_immune(TO, change_distance) of
        true -> [];
        false ->
            combat_dict:save_object(TO1),
            NewDistance = combat_util:distance(TO1),
            ?COMBAT_INFO("process effect change distance ~w,~w,~w",[APos, TPos, NewDistance]),
            save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{distance => min(NewDistance, ?MAX_DISTANCE)}),
            [{distance_changed, Per}]
    end;
%% 治疗
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp = Hp},
    #effect_data{bid = EffectBid, effect_type = add_hp, effect_param = Params}, OrderId, ActiveOrPassive, SkillId, _AccEffect = #{targets_num := TargetsNum, cure_effect_result := BeforeCureEffectResult}) when Hp > 0->
    case combat_buff:has_forbidden_add_hp(TO) of
        true ->
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => 0});
        false ->
            EffectResult = case ActiveOrPassive of
                               by_active ->
                                   combat_util:trigger_passive_skill(APos, when_cure);
                               _ -> []
                           end,
            PassiveEffectResult = trigger_passive_effect(APos, TPos, when_cure, SkillId, EffectBid),
            TemporaryAttr = list_util:keyfind(temporary_attr, EffectResult ++ PassiveEffectResult ++ BeforeCureEffectResult, []),
            ToEffectResult = combat_util:trigger_passive_skill(TPos, APos, when_be_hurt_or_be_cure),
            ToTemporaryAttr = lists:flatten([TAttr || {temporary_attr, TAttr} <- ToEffectResult]),
            ?COMBAT_INFO("temporary attr when cure ~w,~w, ~w  ToTemporaryAttr:~w",[ActiveOrPassive, TemporaryAttr, EffectResult, ToTemporaryAttr]),
            AO0 = combat_dict:object(APos),
            AO1 = add_temporary_attr(AO0, TemporaryAttr),
            TO1 = add_temporary_attr(combat_dict:object(TPos), ToTemporaryAttr),

            %% 伤害系数
            Coefficient = list_util:keyfind(per, Params, 0),
            %% 附加值
            Extra = list_util:keyfind(extra, Params, 0),
            %% 释放者生命上限比例
            APerOfHpMax = list_util:keyfind(actor_hp_max, Params, 0),
            %% 目标生命上限比例
            TPerOfHpMax = list_util:keyfind(target_hp_max, Params, 0),
            %% 伤害比例
            HurtPer = list_util:keyfind(hurt, Params, 0),
            %% 暴击伤害比例
            CritHurtPer = list_util:keyfind(crit_hurt, Params, 0),
            %% 外部增加固定血量
            HpAdd0 = case lists:member({sys_add_hp}, Params) of 
                true -> combat_dict:get_actor_hp();
                _ -> 0 
            end,
            %% 持续伤害造成的伤害值相关
%%            BuffDpsCurt = case lists:keyfind(rand_begin_buff_dps, 1, Params) of
%%                         {_, BuffDpsPer} ->
%%                             L = combat_dict:get_rand_begin_all_dps(),
%%                             case combat_target:is_a(APos) of
%%                                 true ->
%%                                     BuffDps = lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_b(PosTemp)]),
%%                                     BuffDps * BuffDpsPer div ?BASE_DATA;
%%                                 _ ->
%%                                     BuffDps = lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_a(PosTemp)]),
%%                                     BuffDps * BuffDpsPer div ?BASE_DATA
%%                             end;
%%                         _ -> 0
%%                     end,
            BuffDpsCurt = case lists:keyfind(rand_begin_buff_dps_by_num, 1, Params) of
                         {_, BuffDpsPer} ->
                             L = combat_dict:get_rand_begin_all_dps(),
                             case combat_target:is_a(APos) of
                                 true ->
                                     BuffDps = lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_b(PosTemp)]),
                                     util:floor(BuffDps * BuffDpsPer div ?BASE_DATA / TargetsNum);
                                 _ ->
                                     BuffDps = lists:sum([AllDpsTemp || {PosTemp, AllDpsTemp} <- L, combat_target:is_a(PosTemp)]),
                                     util:floor(BuffDps * BuffDpsPer div ?BASE_DATA / TargetsNum)
                             end;
                         _ -> 0
                     end,
            MaxHurt = attack(AO1) * list_util:keyfind(max_cure, Params, 0) div ?BASE_DATA,
            %% 目标损失气血比
            LoseHpPer = list_util:keyfind(cure_by_losehp, TemporaryAttr, 0),

            {IsCrit, HpAdd1} = calc_hp_add(AO1, TO1, Coefficient, Extra, APerOfHpMax, TPerOfHpMax, HurtPer, CritHurtPer, ActiveOrPassive, LoseHpPer, BuffDpsCurt),
            HpAdd = util:if_true(MaxHurt > 0, min(MaxHurt, HpAdd0 + HpAdd1), HpAdd0 + HpAdd1),
            ?COMBAT_INFO("process effect ~w add hp0:~w hp1:~w hp:~w",[TPos, HpAdd0, HpAdd1, HpAdd]),
            %% 保存溢出的血量
            save_cure_overflow(APos, HpAdd),

            %% 辛西娅的buff回的血 要记录在辛西娅的身上
            CurtPos = case lists:keyfind(skill_actor_by_buff, 1, Params) of
                          {_, ActorBuff} ->
                              BuffLists = combat_buff:get_buff_list(APos),
                              case lists:keyfind(ActorBuff, #combat_buff.bid, BuffLists) of
                                  #combat_buff{actor = ActorT} -> ActorT;
                                  _ -> APos
                              end;
                          _ ->
                              APos
                      end,
            combat_statistics:add_curt(CurtPos, TPos, HpAdd),

            combat_dict:save_last_cure(HpAdd),

            %% 判断移除buff
            {NewTO, BuffPlay} =
            case APos == TPos of
                true ->
                    RemoveBuffs = list_util:keyfind(remove_buff, Params, []),
                    combat_buff:clear_remove_buff2(TO, RemoveBuffs);
                _ ->
                    {TO, []}
            end,


            add_hp(NewTO, HpAdd),

            %% 狄俄尼索斯 治疗溢出补护盾处理
            case lists:keyfind(over_hp_to_shield, 1, Params) of
                {over_hp_to_shield, true} ->
                    %% 保存治疗溢出的血量
                    save_over_hp_to_shield(TPos, Hp, HpAdd);
                _ ->
                    skip
            end,

            case list_util:keyfind(eff_play, Params, undefined) of
                sub_effect ->
                    save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => HpAdd, is_crit => IsCrit, buff_list => BuffPlay}),
                    [save_sub_effect_play(TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap)||
                        {TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap} <- combat_dict:temporary_effect_play()];
                _ ->
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => HpAdd, is_crit => IsCrit, buff_list => BuffPlay}),
                    %% 临时加属性的播报
                    [save_effect_play(TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap)||
                        {TempOrderId, TempSkillId, TempAPos, TempTPos, TempEffectBid, TempMap} <- combat_dict:temporary_effect_play()]
            end,
            combat_util:trigger_passive_skill(APos, TPos, when_after_cure),
            []
    end;

%% 复活
do_process_effect_(AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp_max = TargetHpMax, buff_list = _BuffList},
    #effect_data{bid = EffectBid, effect_type = revive, effect_param = Params}, OrderId, ActiveOrPassive, SkillId, _AccEffect) ->
    case combat_buff:has_forbidden_revive(TO) of
        true -> ok;
        false ->
            TPerOfHpMax = list_util:keyfind(target_hp_max, Params, 0),
            %% 伤害系数
            Coefficient = list_util:keyfind(per, Params, 0),
            %% 气血转移系数
            MaxHpMoveToPer = list_util:keyfind(max_hp_move_to_per, Params, 0),
            %% 附加值
            Extra = list_util:keyfind(extra, Params, 0),
            HpAdd = max(1, trunc(TPerOfHpMax / ?BASE_DATA * TargetHpMax + Extra + to_percentage(Coefficient) * attack(AO) + to_percentage(MaxHpMoveToPer) * hp_max(AO))),
            ?COMBAT_INFO("process effect ~w revive hp:~w",[TPos, HpAdd]),
            NewTO1 = combat_buff:clear_ghost_buff(TO),
            RemoveBuffs = list_util:keyfind(remove_buff, Params, []),
            NewTO = combat_buff:clear_remove_buff(NewTO1, RemoveBuffs),
            add_hp(NewTO, HpAdd),
            case MaxHpMoveToPer > 0 of 
                true ->
                    AOHpAdd = -min(trunc(MaxHpMoveToPer * hp_max(AO) / 1000), hp(AO) - 1),
                    add_hp(AO, AOHpAdd),
                    save_effect_play(OrderId, SkillId, APos, APos, EffectBid, #{hp_changed => AOHpAdd, buff_list => []});
                _ -> skip 
            end,

            %% 辛西娅的buff回的血 要记录在辛西娅的身上
            CurtPos = case lists:keyfind(skill_actor_by_buff, 1, Params) of
                          {_, ActorBuff} ->
                              BuffLists = combat_buff:get_buff_list(APos),
                              case lists:keyfind(ActorBuff, #combat_buff.bid, BuffLists) of
                                  #combat_buff{actor = ActorT} -> ActorT;
                                  _ -> APos
                              end;
                          _ ->
                              APos
                      end,

            %% 复活统计 只有神佑/不屈  主动技能的复活需要统计
            case combat_target:is_a(APos) of
                true when ActiveOrPassive =:= by_active ->
                    combat_statistics:add_curt(CurtPos, TPos, HpAdd),
                    combat_dict:put_a_revive_count(2);
                false when ActiveOrPassive =:= by_active ->
                    combat_statistics:add_curt(CurtPos, TPos, HpAdd),
                    combat_dict:put_b_revive_count(2);
                true ->
                    case lists:member(EffectBid, [7002301,7002303,7002305, 7002401,7002403,7002405]) of
                        true -> combat_dict:put_a_revive_count(1);
                        _ -> skip
                    end;
                _ ->
                    case lists:member(EffectBid, [7002301,7002303,7002305, 7002401,7002403,7002405]) of
                         true -> combat_dict:put_b_revive_count(1);
                         _ -> skip
                     end
            end,


            combat_util:trigger_passive_skill(TPos, when_revive),
            BuffPlays = combat_buff:add_buff_when_revive(NewTO),
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => HpAdd, buff_list => BuffPlays})
    end;
%% 播动作
do_process_effect_(#fight_object{pos = APos}, #fight_object{pos = TPos},
    #effect_data{bid = EffectBid, effect_type = action_play}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid);
%% 临时加属性
do_process_effect_(#fight_object{pos = APos} = AO, TO = #fight_object{pos = TPos},
    #effect_data{bid = EffectBid, effect_type = temporary_add_attr, effect_param = AttrToAdd, effect_desc = EffectDesc}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    ?COMBAT_INFO("~w process effect ~w temporary add attr :~w",[APos, TPos, AttrToAdd]),
    NewAttr = process_temporary_attr(AO, TO, AttrToAdd),
    %% 临时加属性播报的order_id 是大于伤害的 order_id  为了保持一直性，在伤害后才加这个播报
    case EffectDesc of
        <<>> -> ok;
        _ ->
            RealPos = case list_util:keyfind(desc_target, AttrToAdd) of
                          target -> TPos;
                          _ -> APos
                      end,
            combat_dict:save_temporary_effect_play({OrderId, SkillId, APos, RealPos, EffectBid, #{id_dead => ?false}})
    end,
    [{temporary_attr, NewAttr}];
%% 临时加命中(仅处理必定命中技能，无需播报)
do_process_effect_(#fight_object{pos = _APos} = AO, TO = #fight_object{pos = _TPos},
    #effect_data{effect_type = temporary_add_hit, effect_param = AttrToAdd}, _OrderId, _ActiveOrPassive, _SkillId, _AccEffect) ->
    ?COMBAT_INFO("~w process effect ~w temporary add attr :~w",[APos, TPos, AttrToAdd]),
    NewAttr = process_temporary_attr(AO, TO, AttrToAdd),
    %% 临时加属性播报的order_id 是大于伤害的 order_id  为了保持一直性，在伤害后才加这个播报
    TemporaryAddHit = list_util:keyfind(hit_rate, NewAttr, 0),
    combat_dict:save_temporary_add_hit(TemporaryAddHit),
    ok;
%% 扣血   直接扣血
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp = Hp, hp_max = HpMax},
    #effect_data{bid = EffectBid, effect_type = reduce_hp, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) when Hp > 0->
    case list_util:keyfind(current_hp, Param, 0) of
        0 ->
            case list_util:keyfind(max_hp, Param, 0) of
                0 -> 
                    case list_util:keyfind(hp_per, Param, 0) of
                        0 -> 
                            case list_util:keyfind(hurt_per, Param, 0) of
                                0 -> ok;
                                HurtPer ->
                                    LastHurt = combat_dict:last_hurt_value(),
                                    HpReduce = trunc(LastHurt * HurtPer / ?BASE_DATA),
                                    add_hp(TO, -HpReduce),
                                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => -HpReduce})
                            end;
                        HpPer ->
                            HpReduce = trunc(Hp * HpPer / ?BASE_DATA),
                            add_hp(TO, -HpReduce),
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => -HpReduce})
                    end;
                HpPer ->
                    HpReduce = trunc(HpMax * HpPer / ?BASE_DATA),
                    add_hp(TO, -HpReduce),
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => -HpReduce})
            end;
        Per ->
            HpReduce = trunc(Hp * Per / ?BASE_DATA),
            add_hp(TO, -HpReduce),
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => -HpReduce})
    end;%% 魅惑
do_process_effect_(#fight_object{pos = APos}, #fight_object{pos = TPos, hp = Hp},
    #effect_data{bid = EffectBid, effect_type = charm}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) when Hp > 0 ->
    case combat_target:other_ally(TPos) of
        [] ->
            [{target_after_charm,TPos}];
        Ally ->
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid),
            [{target_after_charm, util:rand_list(Ally)}]
    end;
%% 平衡气血，血量和气血都取最大的一方的值
do_process_effect_(AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos, distance = TargetDis},
    #effect_data{bid = EffectBid, effect_type = balance_hp_and_distance, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    IsDisChange = list_util:keyfind(dis_change, Param, true),
    DistanceChanged = util:if_true(IsDisChange, TargetDis, 0),
    {ActorHpChanged, TargetHpChanged} =
    case list_util:keyfind(hp_change, Param, max) of
        max ->
            hp_to_max(AO#fight_object{distance = DistanceChanged}, TO);
        exchange ->
            hp_to_exchange(AO#fight_object{distance = DistanceChanged}, TO);
        average ->
            hp_to_average(AO#fight_object{distance = DistanceChanged}, TO);
        all_average ->
            hp_to_all_average(AO#fight_object{distance = DistanceChanged}, TO)
    end,
    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => TargetHpChanged}),
    save_sub_effect_play(OrderId, SkillId, APos, APos, EffectBid, #{hp_changed => ActorHpChanged, distance => DistanceChanged}),
    ok;
%% 破咒
do_process_effect_(#fight_object{pos = APos}, #fight_object{pos = TPos},
    #effect_data{bid = EffectBid, effect_type = effect_curse}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    {BuffPlays, DeadLists} = combat_buff:effect_curse(TPos),
    case DeadLists of
        [_|_] ->
            [combat_util:trigger_passive_skill(D, APos, when_dead)|| D <- DeadLists],
            [[combat_util:trigger_passive_skill(OPos, when_other_dead_once) || OPos <- combat_target:other(DPos)] || DPos <- DeadLists],
            [[combat_util:trigger_passive_skill(OPos, when_ally_dead) || OPos <- combat_target:other_ally(DPos)] || DPos <- DeadLists],
            [[combat_util:trigger_passive_skill(OPos, limit_pos_all_dead) || OPos <- combat_target:other_ally(DPos)] || DPos <- DeadLists],
            [combat_util:trigger_passive_skill(OPos, after_ally_kill_enemy) || OPos <- combat_target:other_ally(APos)],
%%            [[combat_util:trigger_passive_skill(OPos, after_all_ally_kill_enemy) || OPos <- combat_target:all_alive_enemy_object(Pos)] || Pos <- combat_dict:pop_death_mark_deads()],
            [[combat_util:trigger_passive_skill(OPos, when_other_dead) || OPos <- combat_target:other(DPos)] || DPos <- DeadLists];
        _ -> skip
    end,
    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays}),
    [{is_effect_curse, APos}];
%% 援护
do_process_effect_(#fight_object{pos = APos}, #fight_object{pos = TPos}, #effect_data{bid = EffectBid, effect_type = aid_ally},
    _OrderId, _ActiveOrPassive, SkillId, _AccEffect) ->
    %% 援护的数据暂时存起来，在队友受到伤害的时候使用
    ?COMBAT_INFO("aid ally ~w,~w,~w,~w",[TPos, APos, EffectBid, SkillId]),
    combat_dict:save_aid_info(TPos, APos, EffectBid, SkillId),
    ok;
%% 庇佑
do_process_effect_(#fight_object{pos = APos, hp_max = HpMax}, TO = #fight_object{pos = TPos, hp = TargetHp}, #effect_data{bid = EffectBid, effect_type = bless_ally, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect) when TargetHp =:= 0 ->
    ?COMBAT_INFO("bless ally ~w,~w",[APos, TPos]),
    case list_util:keyfind(hp_max_per, Param) of
        undefined ->
            ?ERR("bless ally error ~w",[EffectBid]),
            ok;
        HpPer ->
            HpAdd = trunc(HpMax * HpPer / ?BASE_DATA),
            add_hp(TO, HpAdd),
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{hp_changed => HpAdd})
    end;
%% 召唤
do_process_effect_(#fight_object{pos = APos, lev = Lev}, _TO = #fight_object{pos = TPos}, #effect_data{bid = EffectBid, effect_type = summon, effect_param = Param}, OrderId, _ActiveOrPassive,
    SkillId, _AccEffect) ->
    case list_util:keyfind(unit, Param) of
        undefined ->
            ?ERR("summon failed",[]),
            ok;
        UnitList ->
            Group = combat_util:group(APos),
            {FormationType, _FormationLev} = combat_dict:get_formation(Group),
            #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
            Fun = fun({Pos, MonBid}) ->
                Pos1 = list_util:keyfind(Pos, FightPos),
                UIPos = combat_target:ui_pos(Group, Pos1),
                case combat_dict:object(UIPos) of 
                    none -> %% 位置空着
                        ?COMBAT_INFO("召唤单位apos=~w, group=~w, formation=~w, pos=~w=>~w, mon=~w", [APos, Group, {FormationType, _FormationLev}, Pos, UIPos, MonBid]),
                        FO = unit_monster:to_fight_object(Lev, UIPos, MonBid),
                        FO1 = combat_util:calc_formation_attr(Group, FO),
                        combat_dict:save_object(FO1),
                        combat_dict:add_new_participant(UIPos),
                        {true, combat_util:to_fight_object_p(FO1, Group)};
                    _ -> 
                        ?COMBAT_INFO("召唤单位失败 目标位置已有单位apos=~w, group=~w, formation=~w, pos=~w=>~w, mon=~w", [APos, Group, {FormationType, _FormationLev}, Pos, UIPos, MonBid]),
                        false
                end 
            end,
            case lists:filtermap(Fun, UnitList) of 
                [] -> ok;
                SummonList -> 
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{summon_list => SummonList})
            end
    end;
%% 耐性
do_process_effect_(#fight_object{pos = APos, hp_max = HpMax}, _TO, #effect_data{bid = EffectBid, effect_type = patience, effect_param = Param},
    OrderId, _ActiveOrPassive, SkillId, _AccEffect)  ->
    ?COMBAT_INFO("patience ~w, ~w, ~w",[APos, Param, HpMax]),
    case list_util:keyfind(per, Param) of
        undefined ->
            ok;
        HpPer ->
            Max = HpMax * HpPer div ?BASE_DATA,
            combat_dict:save_temporary_effect_play({OrderId, SkillId, APos, APos, EffectBid, #{is_dead => ?false, sub_effect => true}}),
            %% save_sub_effect_play(OrderId, SkillId, APos, APos, EffectBid, #{}),
            [{max_hurt, Max}]
    end;
%% 暗伤
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp = Hp, hp_max = HpMax, initial_hp_max = InitialHpMax}, #effect_data{bid = EffectBid, effect_type = dark_hurt, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect)  ->
    ?COMBAT_INFO("process dark hurt effect ~w,~w ",[combat_buff:check_immune(TO, dark_hurt), combat_dict:last_hurt_value()]),
    %% 减最大血量
    case combat_buff:check_immune(TO, dark_hurt) of
        true -> ok;
        false ->
            case combat_dict:last_hurt_value() of
                0 -> ok;
                Hurt ->
                    %% 每次不超过最大气血上限的多少
                    MaxPer = list_util:keyfind(max_per, Param, 50) * InitialHpMax div ?BASE_DATA,
                    %% 暗伤值跟伤害有关系
                    Per = list_util:keyfind(per, Param, 50),
                    DarkHurt = min(Hurt * Per div ?BASE_DATA, MaxPer),
                    %% 总共造成的暗伤不超过 60%
                    MinHpMax = list_util:keyfind(max, Param, 600) * InitialHpMax div ?BASE_DATA,
                    NewHpMax = max(HpMax - DarkHurt, MinHpMax),
                    ?COMBAT_INFO("process dark hurt effect ~w,~w, ~w, ~w,~w",[NewHpMax, Per, InitialHpMax, HpMax, Hp]),
                    case NewHpMax < HpMax of
                        true ->
                            NewHp = min(Hp, NewHpMax),
                            TO1 = TO#fight_object{hp = NewHp, hp_max = NewHpMax},
                            combat_dict:save_object(TO1),
                            ?COMBAT_INFO("dark hurt ~w to ~w, val ~w",[APos, TPos, NewHpMax]),
                            save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_DARK_HURT, NewHpMax}]}),
                            ok;
                        false ->
                            ok
                    end
            end
    end;
%% 疗愈，清暗伤
do_process_effect_(#fight_object{pos = APos}, TO = #fight_object{pos = TPos, hp_max = HpMax, initial_hp_max = InitialHpMax}, #effect_data{bid = EffectBid, effect_type = clear_dark_hurt, effect_param = Param}, OrderId, _ActiveOrPassive, SkillId, _AccEffect)  ->
    ?COMBAT_INFO("process clear dark hurt effect ~w, ~w",[APos, TPos]),
    case InitialHpMax =:= HpMax of
        true -> ok;
        false ->
            Per = list_util:keyfind(per, Param, 200),
            NewHpMax = min(HpMax + InitialHpMax * Per div ?BASE_DATA, InitialHpMax),
            TO1 = TO#fight_object{hp_max = NewHpMax},
            combat_dict:save_object(TO1),
            ?COMBAT_INFO("clear dark hurt ~w to ~w",[APos, TPos]),
            save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_DARK_HURT, NewHpMax}]}),
            ok
    end;

do_process_effect_(_APos, _TPos, #effect_data{effect_type = _EffectType}, _OrderId, _ActiveOrPassive, _SkillId, _AccEffect) ->
    ?DEBUG("~w process effect not deal ~w",[_TPos, _EffectType]),
    ok.

special_temporary_attr() ->
    [attr, target_attr, per_min, per_max, ignore_def, hurt_rand].

%% 转换属性
process_temporary_attr(AO, TO, Attr) ->
    process_temporary_attr_(AO, TO, Attr, []).


process_temporary_attr_(_AO, _TO, [], Result) -> Result;
%% 效果描述的目标
process_temporary_attr_(AO, TO, [{desc_target, _} | T], Result) ->
    process_temporary_attr_(AO, TO, T, Result);
process_temporary_attr_(AO, TO, [{AttrName, {buff_num, AddPer, Max}} | T], Result) ->
    case combat_buff:get_buff_num(TO) of
        0 -> process_temporary_attr_(AO, TO, T, Result);
        N ->
            V = min(Max, N * AddPer),
            process_temporary_attr_(AO, TO, T, [{AttrName, V} | Result])
    end;
process_temporary_attr_(AO = #fight_object{pos = Pos}, TO, [{AttrName, {ally_dead_num, AddPer}} | T], Result) ->
    case combat_target:ally_dead_num(Pos) of
        0 -> process_temporary_attr_(AO, TO, T, Result);
        N ->
            process_temporary_attr_(AO, TO, T, [{AttrName, AddPer * N} | Result])
    end;
process_temporary_attr_(AO, TO, [{AttrName, {all_dead_num, AddPer}} | T], Result) ->
    case combat_target:all_dead_num() of
        0 -> process_temporary_attr_(AO, TO, T, Result);
        N ->
            process_temporary_attr_(AO, TO, T, [{AttrName, AddPer * N} | Result])
    end;
process_temporary_attr_(AO = #fight_object{pos = Pos0}, TO, [{all_buff_num, BuffIds, Attrs} | T], Result) ->
    AllBuff = lists:flatten([combat_buff:get_buff_list(Pos)||Pos<- combat_target:all_enemy(Pos0)]),
    case length([CBuff || CBuff = #combat_buff{bid = Bid} <- AllBuff, lists:member(Bid, BuffIds)]) of
        0 -> process_temporary_attr_(AO, TO, T, Result);
        N ->
            Add = [{K, N * V} || {K, V} <- Attrs],
            process_temporary_attr_(AO, TO, T, Add ++ Result)
    end;
process_temporary_attr_(AO = #fight_object{pos = Pos0}, TO, [{need_buff_num, BuffIds, Attrs} | T], Result) -> %% 指定的buff数量
    AllBuff = combat_buff:get_buff_list(Pos0),
    case length([CBuff || CBuff = #combat_buff{bid = Bid} <- AllBuff, lists:member(Bid, BuffIds)]) of
        0 -> process_temporary_attr_(AO, TO, T, Result);
        N ->
            Add = [{K, N * V} || {K, V} <- Attrs],
            process_temporary_attr_(AO, TO, T, Add ++ Result)
    end;
process_temporary_attr_(AO, TO = #fight_object{pos = Pos0}, [{by_buff_group_num, IsByNum, BuffGroupIds, Attrs, Args} | T], Result) -> %% 指定的buff组数量
    AllBuff = combat_buff:get_buff_list(Pos0),
    case lists:sum([util:if_true(is_integer(JoinNum) andalso JoinNum > 0, JoinNum,  1)
        || #combat_buff{group = Group, join_num = JoinNum} <- AllBuff, lists:member(Group, BuffGroupIds)]) of
        0 -> process_temporary_attr_(AO, TO, T, Result);
        _N when IsByNum == ?false ->
            process_temporary_attr_(AO, TO, T, Attrs ++ Result);
        N1 ->
            MaxN = list_util:keyfind(max_buff_num, Args, N1),
            N = min(N1, MaxN),
            Add = [{K, N * V} || {K, V} <- Attrs],
            process_temporary_attr_(AO, TO, T, Add ++ Result)
    end;
process_temporary_attr_(AO, TO, [H | T], Result) ->
    process_temporary_attr_(AO, TO, T, [H | Result]).

%% 处理援护

process_aid(_OrderId, _APos, _Target, _, Hurt, by_passive) -> {Hurt, {0, 0, 0}, [], [], []};
process_aid(_OrderId, _APos, _Target, [], Hurt, _ActiveOrPassive) -> {Hurt, {0, 0, 0}, [], [], []};
process_aid(OrderId, APos, Target, [#combat_buff{actor = Actor, buff_result = Params} |  T], Hurt, ActiveOrPassive) ->
    case combat_dict:object(Actor) of
        #fight_object{hp = Hp, buff_list = _BuffList} when Hp > 0 andalso APos =/= Actor ->
            HurtDec = list_util:keyfind(hurt_dec, Params, 0),
            SelfHurtPer = list_util:keyfind(self_hurt, Params, 0),
            Hurt0 = max(0, trunc(Hurt * (?BASE_DATA - HurtDec) / ?BASE_DATA)),
            SelfHurtT = max(0, trunc((Hurt - Hurt0) * SelfHurtPer / ?BASE_DATA)),

            %% 计算护盾伤害减免效果
            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, combat_dict:object(Actor), SelfHurtT),
            ReduceHurt = util:if_true((SelfHurtT - AntiHurt) > 0, [{Actor, SelfHurtT - AntiHurt}], []),

            %% 计算圣光结界伤害分摊效果
            {SelfHurt, EnchantmentBuffPlays, EnchantDeadLists} = combat_buff:calc_enchantment(Target, APos, AntiHurt),

            combat_statistics:add_hurt(APos, Actor, SelfHurt),
            IsDead = deduct_hp(Actor, SelfHurt),
            ?COMBAT_INFO("process_aid====APos:~w Actor:~w hurt:~w", [APos, Actor, SelfHurt]),
            %% combat_util:trigger_passive_skill(Actor, APos, after_be_hurt_once),
            {Hurt0, {Actor, -SelfHurt, util:atom_to_int(IsDead)}, EnchantmentBuffPlays ++ ReduceBuffPlays, EnchantDeadLists, ReduceHurt};
        _ ->
            process_aid(OrderId, APos, Target, T, Hurt, ActiveOrPassive)
    end;
process_aid(OrderId, APos, Target, [{Actor, EffectBid, _SkillBid} |  T], Hurt, ActiveOrPassive) ->
    case combat_dict:object(Actor) of
        #fight_object{hp = Hp} when Hp > 0 andalso APos =/= Actor ->
            #effect_data{effect_param = Params} = skill_data:get_effect(EffectBid),
            HurtDec = list_util:keyfind(hurt_dec, Params, 0),
            SelfHurtPer = list_util:keyfind(self_hurt, Params, 0),
            Hurt0 = max(0, trunc(Hurt * (?BASE_DATA - HurtDec) / ?BASE_DATA)),
            SelfHurtT = max(0, trunc((Hurt - Hurt0) * SelfHurtPer / ?BASE_DATA)),

            %% 计算护盾伤害减免效果
            {AntiHurt, ReduceBuffPlays} = combat_buff:reduce_hurt_by_shield(none, combat_dict:object(Actor), SelfHurtT),
            ReduceHurt = util:if_true((SelfHurtT - AntiHurt) > 0, [{Actor, SelfHurtT - AntiHurt}], []),

            %% 计算圣光结界伤害分摊效果
            {SelfHurt, EnchantmentBuffPlays, EnchantDeadLists} = combat_buff:calc_enchantment(Target, APos, AntiHurt),

            IsDead = deduct_hp(Actor, SelfHurt),
            combat_statistics:add_hurt(APos, Actor, SelfHurt),
            ?COMBAT_INFO("process_aid====APos:~w Actor:~w hurt:~w", [APos, Actor, SelfHurt]),
            %% combat_util:trigger_passive_skill(Actor, APos, after_be_hurt_once),
            {Hurt0, {Actor, -SelfHurt, util:atom_to_int(IsDead)}, EnchantmentBuffPlays ++ ReduceBuffPlays, EnchantDeadLists, ReduceHurt};
        _ ->
            process_aid(OrderId, APos, Target, T, Hurt, ActiveOrPassive)
    end.
%% @doc 保存播报，给协议用

save_effect_play(OrderId, SkillId, APos, TPos, EffectBid) ->
    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{}).

save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps = #{sub_effect := true}) ->
    save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps#{sub_effect := false});
save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps) ->
    BuffPlay = maps:get(buff_list, OtherMaps, []),
    IsCrit = maps:get(is_crit, OtherMaps, ?false),
    IsHit = maps:get(is_hit, OtherMaps, ?true),
    HpChanged = maps:get(hp_changed, OtherMaps, 0),
    DeadDefault = util:atom_to_int(combat_util:is_dead(TPos)),
    DistanceChanged = maps:get(distance, OtherMaps, -1),
    IsDead = maps:get(is_dead, OtherMaps, DeadDefault),
    IsBlind = maps:get(is_blind, OtherMaps, ?false),
    ActorHpChanged = maps:get(actor_hp_changed, OtherMaps, 0),
    ActorIsDead = maps:get(actor_is_dead, OtherMaps, 0),
    AidActor = maps:get(aid_actor, OtherMaps, 0),
    SummonList = maps:get(summon_list, OtherMaps, []),
    CampRestrain = maps:get(camp_restrain, OtherMaps, 0),
    %% 泰坦活动需要显示当前总伤害和对应的奖励
    {TotalHurt, HurtReward} = case combat_dict:combat_type() of
                                  ?COMBAT_TYPE_GUILD_DUN ->
                                      Hurt = combat_dict:a_group_hurt(),
                                      {Hurt, []};
                                  ?COMBAT_TYPE_MONOPOLY_DUNGEONS ->
                                      Hurt = combat_dict:a_group_hurt(),
                                      {Hurt, []};
                                  ?COMBAT_TYPE_HOLIDAY_NIAN ->
                                      Hurt = combat_dict:a_group_hurt(),
                                      {Hurt, []};
                                  ?COMBAT_TYPE_VALENTINE_BOSS ->
                                      Hurt = combat_dict:a_group_hurt(),
                                      {Hurt, []};
                                  _ -> {0, []}
                              end,
    NewSkillId = case skill_lib:is_normal_skill(SkillId) of 
        true -> 0;
        _ -> SkillId
    end,
    ?COMBAT_INFO("~w pk ~w=======+~w===~ts===~w is_die=~w ~w", [APos, TPos, SkillId, (skill_data:get_skill(SkillId))#skill_data.name, NewSkillId, IsDead, util:get_stacktrace()]),
    EffectPlay = #effect_play{order = OrderId, actor = APos, target = TPos,
        effect_bid = EffectBid, is_crit = IsCrit, is_hit = IsHit, buff_list = BuffPlay,
        hp = hp(TPos), hp_changed = HpChanged, is_dead = IsDead, distance = DistanceChanged,
        is_blind = IsBlind, skill_bid_of_effect = NewSkillId, actor_hp_changed = ActorHpChanged,
        actor_is_dead = ActorIsDead, aid_actor = AidActor, total_hurt = TotalHurt, hurt_reward = HurtReward,
        summon_list = SummonList, camp_restrain = CampRestrain
        },

    case check_effect_play_delay(EffectBid) of 
        true ->
            ?COMBAT_INFO("延时播报处理：~w", [EffectBid]),
            combat_dict:push_effect_play_cache(EffectPlay);
        _ ->
            combat_util:save_effect_play(EffectPlay) 
    end.

check_effect_play_delay(EffectBid) when EffectBid > 0 ->
    #effect_data{extra_param = ExtraParam} = skill_data:get_effect(EffectBid),
    lists:keymember(delay_play, 1, ExtraParam);
check_effect_play_delay(_) -> false.

save_effect_play_delay() ->
    [combat_util:save_effect_play(EffectPlay) || EffectPlay <- combat_dict:pop_effect_play_cache()].

%% 如果已经有effect_play 就加在sub_effect_play 里面
save_sub_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps) ->
    %% 优先保存子效果，不需要先取对应技能的播报
    case combat_dict:pop_skill_play() of
        none ->
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps);
        SP = #skill_play{effect_play = []} ->
            combat_dict:push_skill_play(SP),
            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, OtherMaps);
        SP = #skill_play{effect_play = EffectPlays} ->
            HpChanged = maps:get(hp_changed, OtherMaps, 0),
            DistanceChanged = maps:get(distance, OtherMaps, -1),
            IsHit = maps:get(is_hit, OtherMaps, ?true),
            ExtraEffect = maps:get(extra_effect, OtherMaps, []),
            SubSkillId = util:if_true(skill_lib:is_passive_skill(SkillId), SkillId, 0),
            SubEffectPlay = #sub_effect_play{sub_target = TPos
                ,sub_effect_id = EffectBid
                ,sub_hp_changed = HpChanged
                ,sub_distance = DistanceChanged
                ,sub_is_hit = IsHit
                ,sub_skill_id = SubSkillId
                ,extra_effect = ExtraEffect
            },
            LastEffectPlay = #effect_play{sub_effect_play_list = SubList} = lists:last(EffectPlays),
            NewSubList = SubList ++ [SubEffectPlay],
            NewLastEffectPlay = LastEffectPlay#effect_play{sub_effect_play_list = NewSubList},
            NewEffectPlays = lists:delete(LastEffectPlay, EffectPlays) ++ [NewLastEffectPlay],
            NewSP = SP#skill_play{effect_play = NewEffectPlays},
            combat_dict:push_skill_play(NewSP)
    end.



save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays) ->
    save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays, false).
save_buff_play(OrderId, SkillId, APos, TPos, EffectBid, BuffPlays, Flag) ->
    case lists:member(SkillId, ?COMBAT_BUFF_NO_EXPRESSION) of
        true ->
            ok;
        _ ->
            case combat_dict:pop_skill_play() of
                none ->
                    ?COMBAT_INFO("save_buff_play=0===OrderId:~w SkillId:~w APos=~w TPos=~w EffectBid=~w BuffPlays=~w", [OrderId, SkillId, APos, TPos, EffectBid, BuffPlays]),
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                SP = #skill_play{effect_play = []} ->
                    ?COMBAT_INFO("save_buff_play=1===OrderId:~w SkillId:~w APos=~w TPos=~w EffectBid=~w BuffPlays=~w", [OrderId, SkillId, APos, TPos, EffectBid, BuffPlays]),
                    combat_dict:push_skill_play(SP),
                    save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays});
                SP = #skill_play{effect_play = EffectPlays} ->
                    case lists:last(EffectPlays) of
                        LastEffectPlay = #effect_play{actor = APosT, buff_list = BuffList} when APosT == APos orelse SkillId == 0 orelse (EffectBid == 0 andalso BuffPlays =/= [] andalso Flag =:= true) ->
                            ?COMBAT_INFO("save_buff_play=2==OrderId:~w SkillId:~w APos=~w TPos=~w EffectBid=~w BuffPlays=~w", [OrderId, SkillId, APos, TPos, EffectBid, BuffPlays]),
                            NewLastEffectPlay = LastEffectPlay#effect_play{buff_list = BuffList ++ BuffPlays},
                            NewEffectPlays = lists:delete(LastEffectPlay, EffectPlays) ++ [NewLastEffectPlay],
                            NewSP = SP#skill_play{effect_play = NewEffectPlays},
                            combat_dict:push_skill_play(NewSP);
                        _ ->
                            ?COMBAT_INFO("save_buff_play=3==OrderId:~w SkillId:~w APos=~w TPos=~w EffectBid=~w BuffPlays=~w", [OrderId, SkillId, APos, TPos, EffectBid, BuffPlays]),
                            combat_dict:push_skill_play(SP),
                            save_effect_play(OrderId, SkillId, APos, TPos, EffectBid, #{buff_list => BuffPlays})
                    end
            end
    end.



deal_when_dead(TPos) when is_integer(TPos) ->
    Object  = combat_dict:object(TPos),
    deal_when_dead(Object);
deal_when_dead(Object = #fight_object{pos = Pos}) when is_record(Object, fight_object) ->
    %% 判断自己有没有保命buff
    Object1 = case combat_buff:has_no_dead(Object) of
                true ->
                    Object#fight_object{hp = 1};
                false ->
                    Object
            end,
    case combat_util:is_dead(Object1) of
        true ->
            %% 清行动条，buff
            NewBuffList = combat_buff:clean_buff_when_dead(Object1#fight_object.buff_list),
            ?COMBAT_INFO("单位死亡后未清除的buff:~w", [NewBuffList]),
            save_add_buff_when_dead(Object),
            NewObject = Object1#fight_object{distance = 0, buff_list = NewBuffList},

            ANum = length(combat_target:all_alive_ally(?A_GROUP_HALLOWS_POS)),
            BNum = length(combat_target:all_alive_ally(?B_GROUP_HALLOWS_POS)),
            case combat_target:is_a(Object1#fight_object.pos) of
                true -> combat_dict:put_a_max_num_def(max(0, BNum - ANum + 1));
                _ -> combat_dict:put_b_max_num_def(max(0, ANum - BNum + 1))
            end,

            %% 如果死亡时候触发了被动是使用技能的，先不死，给自己加个buff
            case combat_util:is_trigger_use_skill_when_dead(NewObject) of
                true ->
                    combat_dict:save_object(NewObject#fight_object{hp = 1}),
                    false;
                false ->
                    combat_dict:save_object(NewObject),
                    %% 如果死亡前被加了死亡印记 保存需要播报
                    case combat_buff:has_death_mark(Object) of
                        true ->
                            combat_dict:save_death_mark_deads(Pos);
                        _ ->
                            skip
                    end,
                    true
            end;
        false -> false
    end.

%% 判断增益效果加成
check_buff_positive_effect(#fight_object{pos = Actor, passive_skills = PassiveSkills}, BuffList) ->
    case lists:keyfind(70106, #skill_data.group, PassiveSkills) of
        #skill_data{bid = SkillId, effect_list = [EffBid], cd = Cd} ->
            #effect_data{extra_param = ExtraParam} = skill_data:get_effect(EffBid),
            case lists:keyfind(buff_positive, 1, ExtraParam) of 
                {buff_positive, {Per, AddRound}} ->
                    case combat_util:skill_cd_limit(Actor, SkillId, combat_dict:action_count()) of
                        false ->
                            case util:rand(1, 1000) =< Per of
                                true ->
                                    case do_check_buff_positive_effect_buff(BuffList, []) of
                                        BuffIds = [_ | _] ->
                                            combat_util:save_skill_cd(Actor, SkillId, combat_dict:action_count(), max(0, Cd - 1)),
                                            BuffBid = util:rand_list(BuffIds),
                                            ?COMBAT_INFO("check_buff_positive_effect = ~w, ~w, ~w", [Actor, BuffBid, AddRound]),
                                            combat_dict:set_round_var({Actor, BuffBid}, AddRound),
                                            ok;
                                        _ -> skip 
                                    end;
                                _ ->
                                    skip 
                            end;
                        _ -> skip 
                    end;
                _ ->
                    skip 
            end;
        _ -> skip 
    end.
do_check_buff_positive_effect_buff([], BuffIds) ->
    BuffIds;
do_check_buff_positive_effect_buff([BuffBid | T], BuffIds) ->
    #combat_buff_data{buff_result = BuffResult, positive_or_negative = Positive} = skill_data:get_buff(BuffBid),
    case Positive =:= positive andalso lists:keymember(fake_buff, 1, BuffResult) =/= true of
        true ->
            do_check_buff_positive_effect_buff(T, [BuffBid | BuffIds]);
        _ ->
            do_check_buff_positive_effect_buff(T, BuffIds)
    end.

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%% return effect_type =:= add_attr 的 [#effect_data{}].
attr_effects(PassiveSkills) ->
    AllEffects = lists:flatten([Effects ||#skill_data{effect_list = Effects} <- PassiveSkills]),
    Fun = fun(Id) ->
        #effect_data{effect_type = Type} = Data = skill_data:get_effect(Id),
        case Type of
            dynamic_add_attr -> {true, Data};
            _ -> false
        end
    end,
    lists:filtermap(Fun, AllEffects).

attr_of_effect(FO, Effects) ->
    attr_of_effect_(FO, Effects, []).

attr_of_effect_(_FO, [], Result) -> Result;
attr_of_effect_(FO, [#effect_data{effect_param = Param} | T], Result) ->
    Attr = attr_of_effect1(FO, Param),
    attr_of_effect_(FO, T, Attr ++ Result).

%% 目前只有 血量少于多少，加属性多少 这种效果是被动技能加的战斗属性
%% 其他被动技能加的永久的属性在战斗之前就算好
attr_of_effect1(#fight_object{hp = Hp, hp_max = HpMax}, Param) ->
    case lists:keyfind(hp_per, 1, Param) of
        false -> [];
        {hp_per, Per} = V ->
            C = trunc((HpMax - Hp) / HpMax * 1000 / Per),
            [{Key, Value * C}|| {Key, Value} <- lists:delete(V, Param)]
    end.

%% @doc 计算战斗的伤害系数,伤害系数可能跟属性有关系
get_hurt_coefficient(APos, TPos, Params, TargetsNum) ->
    Per = case list_util:keyfind(per, Params) of
        undefined -> undefined;
        Per0 when is_integer(Per0) -> Per0;
        ParamPer when is_list(ParamPer) ->
            calc_attack_per(APos, TPos, ParamPer);
        {by_target_num, ParamPers, BasePer} ->
            list_util:keyfind(TargetsNum, ParamPers, BasePer);
        {by_buff_group_round, BuffGroup, BasePer, AddPer, MaxPer} ->
            Num = combat_buff:has_buff_by_group_round(APos, BuffGroup),
            min(MaxPer, AddPer * Num + BasePer)
    end,
    PerMin = list_util:keyfind(per_min, Params, 0),
    PerMax = list_util:keyfind(per_max, Params, 0),
    util:if_true(Per =/= undefined, Per, util:rand(PerMin, PerMax)).

%% @doc 计算攻击系数
calc_attack_per(APos, TPos, ParamPer) ->
    AO = combat_dict:object(APos),
    TO = combat_dict:object(TPos),
    BasePer = list_util:keyfind(base, ParamPer, 0),
    DefPPer = list_util:keyfind(def_p, ParamPer, 0) * defend_p(AO) div ?BASE_DATA,
    DefSPer = list_util:keyfind(def_s, ParamPer, 0) * defend_s(AO) div ?BASE_DATA,
    TargetHpPer = list_util:keyfind(target_hp_per, ParamPer, 0) * hp_per(TO) div ?BASE_DATA,
    HpPer = list_util:keyfind(hp_per, ParamPer, 0) * hp_per(AO) div ?BASE_DATA,
    TargetSpeedPer = list_util:keyfind(target_speed, ParamPer, 0) * speed(TO) div ?BASE_DATA,
    SpeedPer = list_util:keyfind(speed, ParamPer, 0) * speed(AO) div ?BASE_DATA,
    BasePer + DefPPer + DefSPer + TargetHpPer + HpPer + TargetSpeedPer + SpeedPer.

%% 减免伤害播报
reduce_hurt_play(Pos, Hurt) when Hurt > 0 ->
    case combat_dict:skill_plays() of 
        [#skill_play{effect_play = [#effect_play{order = OrderId, effect_bid = EffectBid} | _]} | _] ->
            save_sub_effect_play(OrderId, ?NORMAL_SKILL_ID, Pos, Pos, EffectBid, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_BUFF_ABSORB_HURT, Hurt}]});
        _ ->
            save_buff_play(0, ?NORMAL_SKILL_ID, Pos, Pos, 0, []),
            save_sub_effect_play(0, ?NORMAL_SKILL_ID, Pos, Pos, 0, #{extra_effect => [{?COMBAT_SUB_EFFECT_TYPE_BUFF_ABSORB_HURT, Hurt}]}) 
    end,
    ok;
reduce_hurt_play(_Pos, _Hurt) ->
    ok.

%% return is_dead  true | false
deduct_hp(Pos, Hurt) ->
    add_hp(Pos, -Hurt).

add_hp(Pos, Hurt) when is_integer(Pos) ->
    add_hp(combat_dict:object(Pos), Hurt);
add_hp(Object = #fight_object{pos = Pos}, Hurt) ->
    NewHp = hp(Object) + Hurt,
    ?COMBAT_INFO("add_hp pos=~w, hp=~w==>~w hurt=~w ~w hpmax=~w", [Pos, hp(Object), NewHp, Hurt, util:get_stacktrace(),hp_max(Object)]),
    combat_statistics:add_group_hurt(Pos, Hurt),
    case NewHp =< 0 of
        true ->
            combat_dict:save_object(Object#fight_object{hp = 0}),
            [combat_util:trigger_passive_skill(AllyPos, Pos, when_ally_to_be_dead) || AllyPos <- combat_target:all_alive_ally(Pos)],
            Object1 = combat_dict:object(Pos),

            case combat_util:is_dead(Object1) of
                true ->
                    deal_when_dead(Object1);
                false ->
                    false
            end;
        false ->
            Object1 = Object#fight_object{hp = min(max(0, NewHp), hp_max(Object))},
            combat_dict:save_object(Object1),
            false
    end.

%% 计算关联阵容数量的buff
get_buff_by_camp_type(Actor, TO, Params) ->
    case lists:keyfind(buff_by_camp_type, 1, Params) of
        {buff_by_camp_type, CampType, List} ->
            PosList = combat_target:all_ally(Actor),
            Fun = fun(Pos, Acc) ->
                case  combat_dict:object(Pos) of
                    #fight_object{camp_type = CampType} when Actor =/= Pos andalso Pos < 30 -> Acc + 1;
                    _ -> Acc
                end
            end,
            Num = lists:foldl(Fun, 0, PosList),
            list_util:keyfind(Num, List, []);
        {buff_by_camp_type, List} ->
            CampType = camp_type(TO),
            list_util:keyfind(CampType, List, []);
        _ ->
            []
    end.

%% @doc 判断是不是拉条技能
is_add_distance_effect(EffectData = #effect_data{effect_type = change_distance, effect_param = Param}) ->
    case lists:keyfind(can_trigger, 1, Param) of
        {can_trigger, ?false} -> false;
        _ ->
            is_add_distance_effect_(EffectData#effect_data{effect_param = lists:keydelete(can_trigger, 1, Param)})
    end;
is_add_distance_effect(_EffectData) ->
    false.

is_add_distance_effect_(#effect_data{effect_type = change_distance, effect_param = [{current, Per} | _]}) when Per > 0->
    true;
is_add_distance_effect_(#effect_data{effect_type = change_distance, effect_param = [{max, Per} | _]}) when Per > 0 andalso Per =/= ?BASE_DATA ->
    true;
is_add_distance_effect_(_) -> false.

change_distance(TO = #fight_object{distance = Dis}, [{current, Per0} | _]) ->
    Per = combat_buff:buff_changed_distance(TO, current, Per0),
    NewDis = case Per >= 0 of
                 true ->
                     max(0, trunc(Dis * (1 + to_percentage(Per))));
                 false ->
                     max(0, trunc(min(?MAX_DISTANCE, Dis) * (1 + to_percentage(Per))))
             end,
    {TO#fight_object{distance = NewDis}, Per};
change_distance(TO = #fight_object{distance = Dis, pos = Pos}, [{max, Per0} | _]) ->
    Per = combat_buff:buff_changed_distance(TO, max, Per0),
    case Per0 of
        ?BASE_DATA -> combat_dict:save_next_pos(Pos);    %% 如果是per=1000 ，则下次肯定是这个人出手
        _ -> pass
    end,
    NewDis = case Per >= 0 of
                 true ->
                     max(0, trunc(Dis + ?MAX_DISTANCE * to_percentage(Per)));
                 false ->
                     max(0, trunc(min(?MAX_DISTANCE, Dis) + ?MAX_DISTANCE * to_percentage(Per)))
             end,
    {TO#fight_object{distance = NewDis}, Per};
change_distance(TO = #fight_object{distance = Dis}, [add_from_enemy | _]) ->
    case combat_dict:distance_cleared() of
        0 -> {TO, 0};
        Per ->
            NewDis = max(0, trunc(Dis + ?MAX_DISTANCE * to_percentage(Per))),
            {TO#fight_object{distance = NewDis}, 0}
    end;
change_distance(TO, _) ->
    {TO, 0}.

%% 有庇佑的伙伴最先收到伤害
process_hurt_target_sequence([T], _) ->
    [T];
process_hurt_target_sequence(Targets0, hurt) ->
    case combat_dict:bless_ally_pos() of
        [] -> Targets0;
        PosList ->
            lists:sort(fun(A, B) ->
                case lists:member(A, PosList) of
                    true -> true;
                    false -> not lists:member(B, PosList)
                end
            end, Targets0)
    end;
process_hurt_target_sequence(Targets0, _) ->
    Targets0.


%% @doc 计算伤害
%% hurtType 伤害类型 物理  法术
%% coefficient 系数  效果配置中 {per, xxx}等
%% extraval 附加值   效果配置中 {extra, xxx}
%% ignordef 无视防御
%% extraenhance 特定buff增强 效果配置中 {enhance_by_buff_style, xxx} {enhance_by_buff, xxx}
%% IsBlinding 是否是致盲，致盲会减少伤害，HurtDec是减少伤害的千分比
%% HurtOfAttr 跟自己属性有关的伤害，
%% HurtOfTargetAttr 跟目标属性有关的伤害
%% MaxHurt 能打的最大伤害，0表示没有这个限制
calc_hurt(AO, TO = #fight_object{pos = TPos}, SkillId, HurtType, Coefficient, ExtraVal, IgnoreDef, ExtraEnhance, {IsBlinding, HurtDec}, HurtOfAttr, HurtOfTargetAttr, HurtOfTargetAttrByCareer, MaxHurt, RealHurtOfTemAttr, TarRealHurtOfTemAttr, RealDps, TargetsNum, TemporaryAttr, RealHurtOfTemAttr2, TarRealHurtOfTemAttr2, IgnoreShield, EffectParam, ActiveOrPassive) ->
    %% 基本攻击力
    BaseHurt0 = trunc(attack(AO, EffectParam) + ExtraVal),
    BaseHurt = trunc(BaseHurt0 * ( 1 + to_percentage(ExtraEnhance))),
    %% 伤害加深 伤害减免
    CampHurtAdd = combat_halo_data:get_camp_type_dam({camp_type(AO), camp_type(TO)}),
    BuffHurtAdd = combat_buff:hurt_add_by_buff(TO),
    BuffHurtAdd2 = combat_buff:hurt_add_by_buff2(AO, TO, SkillId),
    HurtAdd = damage_deepened(HurtType, AO) + CampHurtAdd + BuffHurtAdd - damage_reduction(HurtType, TO) + BuffHurtAdd2,
    ?COMBAT_INFO("damage_deepened=~w CampHurtAdd=~w BuffHurtAdd=~w damage_reduction=~w, BuffHurtAdd2=~w", [damage_deepened(HurtType, AO), CampHurtAdd, BuffHurtAdd, damage_reduction(HurtType, TO), BuffHurtAdd2]),
    %% 目标防御
    TargetDef = trunc((1 - to_percentage(IgnoreDef)) * defend(HurtType, TO)),
    %% 防御转免伤率
    DefVal = TargetDef / (TargetDef + 2 * (lev(TO) - 1) + 600),
    %% 技能效果属性 加成减免 {attr,[]}  {target_attr, []}
    AttrHurt = hurt_of_attr(AO, TO, HurtOfAttr, HurtOfTargetAttr, HurtOfTargetAttrByCareer),

    %% 伤害计算 = ((攻击 - 防御) * 技能系数 + 技能附加值) * (伤害加深减免)
    %% TempHurt = util:ceil(max(attack(AO) * 0.15, trunc((BaseHurt - TargetDef) * to_percentage(Coefficient) + AttrHurt) * (1 + to_percentage(HurtAdd)))),
    %% 伤害计算 = (攻击 * 技能系数 * (1-免伤率) + 技能附加值) * (伤害加深减免)
    %% 保底伤害移到计算护盾前 在计算魔甲技能时需要在计算的伤害不受暴击影响
    TempHurt = trunc(trunc(BaseHurt * to_percentage(Coefficient)/TargetsNum * (1 - DefVal) + AttrHurt) * (1 + to_percentage(HurtAdd))),

    %% 计算暴击伤害 增加判断:存在real_attr的伤害配置时，不会暴击
    {IsCrit, HurtAfterCrit} =
        case IsBlinding orelse combat_buff:has_forgotten(AO)
            orelse combat_buff:has_forgotten1(AO) orelse combat_buff:has_forgotten3(AO)
            orelse RealHurtOfTemAttr=/=[] orelse TarRealHurtOfTemAttr =/= [] orelse RealDps =/= 0
            orelse RealHurtOfTemAttr2=/=[] orelse TarRealHurtOfTemAttr2 =/= []
        of
            true ->
                %% 致盲和忘却都不能暴击
                %% 致盲会减少伤害
                ?COMBAT_INFO("===TempHurt:~w HurtDec:~w", [TempHurt, HurtDec]),
                {?false, TempHurt * max(0, (?BASE_DATA - HurtDec)) div ?BASE_DATA };
            false ->
                case is_crit(AO, TO) of
                    true -> {?true, TempHurt * crit_ratio(AO)};
                    false -> {?false, TempHurt}
                end
        end,

    NumHurtPer =
    case combat_dict:get_other_num_hurt_per() of
        {DpsNum, NumT, NumPer} when NumT > 0 andalso DpsNum>0 -> NumPer;
        _ -> ?BASE_DATA
    end,

    %% hurt per 是在使用技能的时候存起来的，默认都是1000，目前是连击的时候有用到
    Hurt0_0 = trunc(HurtAfterCrit * combat_dict:hurt_per() / ?BASE_DATA * NumHurtPer / ?BASE_DATA),

    %% 真实附加的属性伤害
    Hurt0_1 = hurt_of_attr_(AO, RealHurtOfTemAttr) + Hurt0_0,
    Hurt0_2 = hurt_of_attr_(TO, TarRealHurtOfTemAttr) + Hurt0_1,
    Hurt0_3 = Hurt0_2 + RealDps,

    Hurt0_4 = trunc(combat_dict:hurt_per() / ?BASE_DATA * hurt_of_attr_(TO, TarRealHurtOfTemAttr2)) + Hurt0_3,
    Hurt0_5 = util:ceil(max(attack(AO) * 0.03, Hurt0_4 + trunc(combat_dict:hurt_per() / ?BASE_DATA * hurt_of_attr_(AO, RealHurtOfTemAttr2)))),

    %% 伤害波动处理
    Hurt0_6 = case lists:keyfind(hurt_rand, 1, TemporaryAttr) of
        {hurt_rand, {MinPer, MaxPer}} -> util:ceil(Hurt0_5 * util:rand(MinPer, MaxPer) / 1000);
        _ -> Hurt0_5
    end,

    %% 伤害上限
    Hurt0 = case MaxHurt of
        0 -> 
            case lists:keyfind(max_hurt_by_last_hurt, 1, EffectParam) of 
                {max_hurt_by_last_hurt, LastHurtPer} ->
                    LastRealHurt = list_util:keyfind(TPos, combat_dict:get_last_real_hurt(), 1),
                    min(Hurt0_6, round(LastHurtPer * LastRealHurt / 1000));
                _ ->
                    Hurt0_6 
            end;
        _ -> min(Hurt0_6, MaxHurt)
    end,
    case ActiveOrPassive of
        by_active -> combat_dict:acc_last_real_hurt({TPos, Hurt0});
        _ -> skip 
    end,

    %% 护盾,这个函数会改变TO
    IgnoreShieldHurt = util:ceil(Hurt0 * IgnoreShield /1000),
    ShieldHurt = max(0, util:ceil(Hurt0 * (1000 - IgnoreShield) / 1000)),
    {Hurt1, BuffPlays} = combat_buff:reduce_hurt_by_shield(AO, TO, ShieldHurt),

    BuffAbsorbHurt = max(0, ShieldHurt - Hurt1),

    ?COMBAT_INFO("~w attack ~w calc hurt ~w Coefficient:~w,BaseHurt:~w,~w,hurt_add:~w, ~w,iscrit ~w, hurt ~w DefVal=~w, AttrHurt=~w MaxHurt=~w Temporary=~w NumHurtPer=~w RealDps=~w IgnoreShield=~w IgnoreShieldHurt=~w speed=~w",[combat_util:pos(AO), combat_util:pos(TO), attack(AO), Coefficient, BaseHurt, HurtAfterCrit, HurtAdd, TargetDef, IsCrit, [Hurt0_0, Hurt0_1, Hurt0_2, Hurt0_3, Hurt0_4, Hurt0, Hurt0_5, Hurt0_6, Hurt1, BuffAbsorbHurt], DefVal, AttrHurt, MaxHurt, TemporaryAttr, NumHurtPer, RealDps, IgnoreShield, IgnoreShieldHurt, speed(AO)]),

    {IsCrit, Hurt1 + IgnoreShieldHurt, BuffAbsorbHurt, BuffPlays}.

%% 临时伤害计算
temp_be_hurt(APos, TPos, Hurt) ->
    combat_dict:set_temp_be_hurt(TPos, Hurt),
    EffectResultT = combat_util:trigger_passive_skill(TPos, APos, temp_be_hurt),
    ?COMBAT_INFO("temp_be_hurt  ~w===~w === ~w, Hurt=~w", [APos, TPos, EffectResultT, Hurt]),
    case lists:keyfind(temporary_attr, 1, EffectResultT) of 
        {_, L = [_ | _]} ->
            case lists:keyfind(temp_be_hurt, 1, L) of 
                {_, Per} -> round(Per * Hurt / 1000);
                _ -> Hurt 
            end;
        _ ->
            Hurt 
    end.

%% 跟属性有关的伤害

hurt_of_attr(AO, TO, HurtOfAttr, HurtOfTargetAttr, HurtOfTargetAttrByCareer) ->
    hurt_of_attr_(AO, HurtOfAttr) + hurt_of_attr_(TO, HurtOfTargetAttr) + hurt_of_attr2_(TO, HurtOfTargetAttrByCareer).

hurt_of_attr2_(AO = #fight_object{career = Career}, HurtOfTargetAttrByCareer) ->
    HurtOfAttr = list_util:keyfind(Career, HurtOfTargetAttrByCareer, []),
    hurt_of_attr_(AO, HurtOfAttr, 0) div ?BASE_DATA.

hurt_of_attr_(AO, HurtOfAttr) ->
    hurt_of_attr_(AO, HurtOfAttr, 0) div ?BASE_DATA.

hurt_of_attr_(_AO, [], Hurt) -> Hurt;
hurt_of_attr_(AO = #fight_object{pos = APos}, [{Attr, {reduce_buff, Per}} | T], Hurt) ->
    %% 属性伤害跟清掉的buff有关系
    ?COMBAT_INFO("赫拉清buff计算 ~w",[{APos, combat_dict:get_reduce_buff_num(APos)}]),
    case combat_dict:get_reduce_buff_num(APos) of
        0 -> hurt_of_attr_(AO, T, Hurt);
        N -> hurt_of_attr_(AO, [{Attr, Per * N} | T], Hurt)
    end;
hurt_of_attr_(AO, [{hp, P} | T], Hurt) ->
    hurt_of_attr_(AO, T, Hurt + hp(AO) * P);
hurt_of_attr_(AO, [{hp_max, P} | T], Hurt) ->
    ?COMBAT_INFO("血量上限:~w", [{hp_max(AO), P}]),
    hurt_of_attr_(AO, T, Hurt + hp_max(AO) * P);
hurt_of_attr_(AO, [{speed, P} | T], Hurt) ->
    hurt_of_attr_(AO, T, Hurt + speed(AO) * P);
hurt_of_attr_(AO, [{speed_per_lev_control, P} | T], Hurt) ->
    hurt_of_attr_(AO, T, Hurt + speed(AO) * lev(AO) * P);
hurt_of_attr_(AO = #fight_object{fight_attr = FightAttr}, [{def, P} | T], Hurt) ->
    %% 跟防御有关的伤害，是取物防和法防的最大值
    Def = attr_data:get_attr_val(FightAttr, def) + max(attr_data:get_attr_val(FightAttr, def_s), attr_data:get_attr_val(FightAttr, def_p)),
    hurt_of_attr_(AO, T, Def * P + Hurt);
hurt_of_attr_(AO = #fight_object{fight_attr = FightAttr}, [{def_s, P} | T], Hurt) ->
    Def = attr_data:get_attr_val(FightAttr, def) + attr_data:get_attr_val(FightAttr, def_s),
    hurt_of_attr_(AO, T, Def * P + Hurt);
hurt_of_attr_(AO = #fight_object{fight_attr = FightAttr}, [{def_p, P} | T], Hurt) ->
    Def = attr_data:get_attr_val(FightAttr, def) + attr_data:get_attr_val(FightAttr, def_p),
    hurt_of_attr_(AO, T, Def * P + Hurt);
hurt_of_attr_(AO = #fight_object{fight_attr = FightAttr}, [{Attr, P} | T], Hurt) ->
    Hurt1 = attr_data:get_attr_val(FightAttr, Attr) * P + Hurt,
    hurt_of_attr_(AO, T, Hurt1).



%% 加血
calc_hp_add(AO, TO, Coefficient, ExtraVal, APerOfHpMax, TPerOfHpMax, PerOfHurt, CritHurtPer, ActiveOrPassive, LoseHpPer, BuffDpsCurt) ->
    Cure0 = attack(AO) * to_percentage(Coefficient) + ExtraVal + to_percentage(APerOfHpMax) * hp_max(AO)
                + to_percentage(TPerOfHpMax) * hp_max(TO) ,
    CureOfHurt = combat_dict:last_hurt_value() * to_percentage(PerOfHurt),
    CritCureOfHurt = combat_dict:last_crit_hurt_value() * to_percentage(CritHurtPer),
    BaseCure = trunc(Cure0 + CureOfHurt + CritCureOfHurt + BuffDpsCurt),
    %% 加血没有暴击
    CureAdd = cure(AO) + be_cure(TO) + (hp_max(TO) - hp(TO)) * LoseHpPer / hp_max(TO),
    Cure =
    case ActiveOrPassive of
        by_active ->
            %% 法连时治疗减半
            max(0, trunc(BaseCure * (1 + to_percentage(CureAdd)) * combat_dict:curt_per() / ?BASE_DATA));
        _ ->
            max(0, trunc(BaseCure * (1 + to_percentage(CureAdd))))
    end,
%%    Cure = max(0, trunc(BaseCure * (1 + to_percentage(CureAdd)) * combat_dict:curt_per() / ?BASE_DATA)),
    ?COMBAT_INFO("~w cure ~w calc cure iscrit ~w, cure ~w cure_up~w, cure_dent ~w LoseHpPer=~w",[combat_util:pos(AO), combat_util:pos(TO), ?false, Cure, cure(AO), be_cure(TO), LoseHpPer]),

    {?false, Cure}.


is_hurt_hit(AO, TO, TemporaryAddHit) ->
    %% 伤害不算效果命中
    ?COMBAT_INFO("伤害命中：~w", [{hit(AO), combat_halo_data:get_camp_type_hit_rate({camp_type(AO), camp_type(TO)}), TemporaryAddHit}]),
    HitRate = hit(AO) + combat_halo_data:get_camp_type_hit_rate({camp_type(AO), camp_type(TO)}) + TemporaryAddHit,
    DodgeRate = min(?BASE_DATA - HitRate + dodge(TO), ?BASE_DATA),
    ?COMBAT_INFO("伤害命中：~w", [{HitRate, dodge(TO)}]),
    util:rand(1, ?BASE_DATA) >= DodgeRate.
is_hurt_hit(AO, TO) ->
    %% 伤害不算效果命中
    HitRate = hit(AO) + combat_halo_data:get_camp_type_hit_rate({camp_type(AO), camp_type(TO)}),
    DodgeRate = min(?BASE_DATA - HitRate + dodge(TO), ?BASE_DATA),
    util:rand(1, ?BASE_DATA) >= DodgeRate.

is_behead(AO, _TO = #fight_object{hp = Hp, hp_max = HpMax}, Params) ->
    %% 是否为斩杀 (海拉技能处理)
    case lists:keyfind(kill_target, 1, Params) of
        {kill_target, {hp_per, HpPer}, {max_hurt, AtkPer}} ->
            THpPer = trunc(Hp / HpMax * ?BASE_DATA),
            MaxHurt = attack(AO) * AtkPer div ?BASE_DATA,
            case THpPer =< HpPer of
                true ->
                    ?COMBAT_INFO("斩杀判断成功,Hp:~w, THpPer:~w, MaxHurt:~w", [Hp, THpPer, MaxHurt]),
%%                    Hurt = util:if_true(MaxHurt >= Hp, trunc(HpMax * HpPer / ?BASE_DATA), MaxHurt),
                    Hurt = util:if_true(MaxHurt >= Hp, MaxHurt, MaxHurt),
                    {true, Hurt};
                _ -> false
            end;
        _ -> false
    end.

%% normal_hit不算效果命中和效果抵抗
is_effect_hit(_AO, _TO, BaseHitRate, normal_hit) ->
    case util:rand(1, ?BASE_DATA) =< BaseHitRate of
        true -> true;
        false -> false
    end;
is_effect_hit(_AO, _TO, BaseHitRate, attr_hit) ->
    case util:rand(1, ?BASE_DATA) =< BaseHitRate of
        true -> true;
        false -> false
    end;
is_effect_hit(AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos}, BaseHitRate, skill_hit_magic_only) ->
    Hit = case combat_target:is_ally(APos, TPos) of
              true -> BaseHitRate + effect_hit(AO); %% 友方不计算效果抵抗
              _ -> BaseHitRate - effect_dodge(TO)
          end,
    ?COMBAT_INFO("效果命中测试:~w", [{BaseHitRate, effect_hit(AO), effect_dodge(TO)}]),
    util:rand(1, ?BASE_DATA) =< Hit;
is_effect_hit(AO = #fight_object{pos = APos}, TO = #fight_object{pos = TPos}, BaseHitRate, effect_hit) ->
    Hit = case combat_target:is_ally(APos, TPos) of
        true -> BaseHitRate + effect_hit(AO); %% 友方不计算效果抵抗
        _ -> BaseHitRate + effect_hit(AO) - effect_dodge(TO)
    end,
    ?COMBAT_INFO("效果命中测试:~w", [{BaseHitRate, effect_hit(AO), effect_dodge(TO)}]),
    util:rand(1, ?BASE_DATA) =< Hit.

is_crit(AO, TO) ->
    util:rand(1, ?BASE_DATA) < (crit_rate(AO) - tenacity(TO)).

%% 每个回合能触发的这个被动的限制次数
is_use_skill_limit(Pos, SkillId, MaxTriggerCount) ->
    combat_dict:use_skill_count({Pos, SkillId}) >= MaxTriggerCount.

%% 反击不会触发反击
is_use_skill_limit(Pos1, Pos2, SkillId, MaxTriggerCount) ->
    (combat_dict:use_skill_count({Pos1, SkillId}) + combat_dict:use_skill_count({Pos2, SkillId})) >= MaxTriggerCount.

%% 所有友方的攻击
all_ally_atk(Pos) ->
    AllAlly = combat_target:all_ally_objects(Pos),
    lists:sum([attack(O) || O <- AllAlly]).

attr(Pos, AttrName) when is_integer(Pos) ->
    #fight_object{fight_attr = Attr} = combat_dict:object(Pos),
    attr_data:get_attr_val(Attr, AttrName).

save_cure_overflow(APos, HpAdd) ->
    #fight_object{hp = Hp, hp_max = HpMax} = combat_dict:object(APos),
    case HpAdd - (HpMax - Hp) of
        V when V =< 0 -> pass;
        V ->
            combat_dict:save_cure_overflow(APos, V)
    end.

save_over_hp_to_shield(APos, Hp, HpAdd) ->
    #fight_object{hp_max = HpMax} = combat_dict:object(APos),
    case HpAdd - (HpMax - Hp) of
        V when V =< 0 -> pass;
        V ->
            ?COMBAT_INFO("站位:~w 治疗量: ~w  当前血量:~w 血量上限:~w  溢出量:~w ",[APos, HpAdd, Hp, HpMax, HpAdd - (HpMax - Hp)]),
            combat_dict:save_over_hp_to_shield(APos, V)
    end.

%%%%%%%%%%%%%%%

hp_to_max(AO = #fight_object{hp = ActorHp}, TO = #fight_object{hp = TargetHp}) ->
    MaxPer = max(hp_per(AO), hp_per(TO)),
    NewActorHp = max(trunc(MaxPer * hp_max(AO) / ?BASE_DATA), ActorHp),
    NewTargetHp = max(trunc(MaxPer * hp_max(TO) / ?BASE_DATA), TargetHp),
    TargetHpChanged = max(0, NewTargetHp - TargetHp),
    ActorHpChanged = max(0, NewActorHp - ActorHp),
    combat_dict:save_object(AO#fight_object{hp = NewActorHp}),
    combat_dict:save_object(TO#fight_object{hp = NewTargetHp}),
    {ActorHpChanged, TargetHpChanged}.

hp_to_exchange(AO = #fight_object{hp = ActorHp}, TO = #fight_object{hp = TargetHp}) ->
    NewActorHp = trunc(hp_per(TO) * hp_max(AO) / ?BASE_DATA),
    NewTargetHp = trunc(hp_per(AO) * hp_max(TO) / ?BASE_DATA),
    combat_dict:save_object(AO#fight_object{hp = NewActorHp}),
    combat_dict:save_object(TO#fight_object{hp = NewTargetHp}),
    {NewActorHp - ActorHp, NewTargetHp - TargetHp}.

hp_to_average(AO = #fight_object{hp = ActorHp}, TO = #fight_object{hp = TargetHp}) ->
    Per = (hp_per(AO) + hp_per(TO)) div 2,
    NewActorHp = trunc(Per * hp_max(AO) / ?BASE_DATA),
    NewTargetHp = trunc(Per * hp_max(TO) / ?BASE_DATA),
    {NewActorHp - ActorHp, NewTargetHp - TargetHp}.

%% @todo 默认为精灵技能，所以不会给施法者自身变化血量
hp_to_all_average(_AO = #fight_object{pos = APos, hp = ActorHp}, _TO = #fight_object{pos = BPos, hp = TargetHp}) ->
    case combat_dict:get_hp_to_all_average(APos) of
        AverageHp when is_integer(AverageHp) andalso AverageHp > 0 ->
            ActorHpChange = util:if_true(APos >=30, 0, AverageHp - ActorHp),
            BctorHpChange = util:if_true(BPos >=30, 0, AverageHp - TargetHp),
            {ActorHpChange, BctorHpChange};
        _ ->
            PosList = combat_target:all_alive_ally_object(APos),
            Num = length(PosList),
            AllHp = lists:sum([HpT || #fight_object{hp = HpT}<- PosList]),
            AverageHp = util:ceil(AllHp / Num),
            combat_dict:save_hp_to_all_average(APos, AverageHp),
            ?DEBUG("平衡血量PosList=~w, Num=~w, AllHp=~w, AverageHp=~w", [[PosT || #fight_object{pos = PosT}<- PosList], Num, AllHp, AverageHp]),
            ActorHpChange = util:if_true(APos >=30, 0, AverageHp - ActorHp),
            BctorHpChange = util:if_true(BPos >=30, 0, AverageHp - TargetHp),
            {ActorHpChange, BctorHpChange}
    end.

%%%%%%%%%%%%%%



%% 血量
hp(Pos) when is_integer(Pos) ->
    hp(combat_dict:object(Pos));
hp(#fight_object{hp = Hp}) -> Hp;
hp(undefined) -> 0.  %% 或返回 undefined，根据业务需求决定

%% 最大血量
hp_max(Pos) when is_integer(Pos) ->
    hp_max(combat_dict:object(Pos));
hp_max(#fight_object{hp_max = HpMax}) -> HpMax;
hp_max(undefined) -> 0.  %% 或返回 undefined，根据业务需求决定

%% 血量千分比
hp_per(Pos) when is_integer(Pos) ->
    hp_per(combat_dict:object(Pos));
hp_per(#fight_object{hp = Hp, hp_max = HpMax}) ->
    trunc(Hp / HpMax * ?BASE_DATA);
hp_per(undefined) -> 0.  %% 或返回 undefined，根据业务需求决定
lev(#fight_object{lev = Lev}) -> Lev.
speed(Pos) when is_integer(Pos) -> 
    speed(combat_dict:object(Pos));
speed(#fight_object{fight_attr = #attr{speed = Speed}}) -> Speed.
%% 命中
hit(#fight_object{fight_attr = #attr{hit_rate = Hit}}) -> Hit.
%% 闪避
dodge(#fight_object{fight_attr = #attr{dodge_rate = Dodge}}) -> Dodge.
%% 暴击
crit_rate(#fight_object{fight_attr = #attr{crit_rate = CritRate}}) -> CritRate.
%% 抗暴
tenacity(#fight_object{fight_attr = #attr{tenacity = Tenacity}}) -> Tenacity.
%% 暴伤
crit_ratio(#fight_object{fight_attr = #attr{crit_ratio = CritRatio}}) -> to_percentage(CritRatio).
%% 伤害加深 + 物理伤害加深 / 伤害加深 + 法术伤害加深
damage_deepened(physical, #fight_object{pos = Pos, fight_attr = #attr{dam = DamDeepened, dam_p = DamP}}) -> 
    DamDeepened + DamP + combat_dict:get_damage_deepened(combat_util:group(Pos));
damage_deepened(spells, #fight_object{pos = Pos, fight_attr = #attr{dam = DamDeepened, dam_s = DamS}}) -> 
    DamDeepened + DamS + combat_dict:get_damage_deepened(combat_util:group(Pos)).
%% 伤害减免  物理/法术伤害减免
damage_reduction(physical, #fight_object{pos = Pos, fight_attr = #attr{res = DamReduction, res_p = RedP}}) -> 
    DamReduction + RedP + combat_dict:get_damage_reduction(combat_util:group(Pos));
damage_reduction(spells, #fight_object{pos = Pos, fight_attr = #attr{res = DamReduction, res_s = RedS}}) -> 
    DamReduction + RedS + combat_dict:get_damage_reduction(combat_util:group(Pos)).
%% 攻击
attack(Pos) when is_integer(Pos) ->
    case combat_dict:object(Pos) of
        FO = #fight_object{} ->
            attack(FO);
        _ ->
            case combat_target:all_ally_objects(Pos) of
                [FO = #fight_object{} | _] ->
                    attack(FO);
                _ ->
                    ?ERR("当前战斗取不到指定位置的攻击力~w", [{Pos, combat_target:all_ally_objects(Pos)}]),
                    500
            end
    end;
%%    attack(combat_dict:object(Pos));
attack(#fight_object{fight_attr = #attr{atk = Atk}}) -> Atk.

attack(F = #fight_object{pos = Pos}, EffectParam) when Pos =:= ?A_GROUP_SYS_POS orelse Pos =:= ?B_GROUP_SYS_POS ->
    case lists:keymember(get_max_atk, EffectParam) of 
        true ->
            case combat_target:ally_target_by(Pos, max, atk, [Pos], 1) of 
                [Pos1 | _] -> attack(Pos1);
                _Err -> 
                    ?ERR("get_max_atk fail==~w =~w", [Pos, _Err]),
                    attack(F) 
            end;
        _ -> 
            attack(F)
    end;
attack(F, _) ->
    attack(F).

%% 基础攻击
base_attack(Pos) when is_integer(Pos) ->
    base_attack(combat_dict:object(Pos));
base_attack(#fight_object{base_attr = #attr{atk = Atk}}) -> Atk.

%% 基础速度
base_speed(Pos) when is_integer(Pos) ->
    base_speed(combat_dict:object(Pos));
base_speed(#fight_object{base_attr = #attr{speed = Speed}}) -> Speed.

defend(physical, FO) -> defend_p(FO);
defend(spells, FO) -> defend_s(FO).
%% 物理防御
defend_p(#fight_object{fight_attr = #attr{def_p = DefendP, def = Defend}}) -> Defend + DefendP.
%% 法术防御
defend_s(#fight_object{fight_attr = #attr{def_s = DefendS, def = Defend}}) -> Defend + DefendS.
%% 效果命中
effect_hit(#fight_object{pos = Pos, fight_attr = #attr{hit_magic = EffectHit}}) -> 
    EffectHit + combat_dict:get_effect_hit(combat_util:group(Pos)).
%% 效果抵抗
effect_dodge(#fight_object{pos = Pos, fight_attr = #attr{dodge_magic = EffectDodge}}) -> 
    EffectDodge + combat_dict:get_effect_dodge(combat_util:group(Pos)).
%% 治疗提升
cure(#fight_object{fight_attr = #attr{cure = Cure}}) -> Cure.
%% 被治疗提升
be_cure(#fight_object{fight_attr = #attr{be_cure = BeCure}}) -> BeCure.
%% 阵营
camp_type(Pos) when is_integer(Pos) ->
    camp_type(combat_dict:object(Pos));
camp_type(#fight_object{camp_type = CampType}) -> CampType.
%% 阵营
career(#fight_object{career = Career}) -> Career.
%% 持续伤害减免
toughness(#fight_object{fight_attr = #attr{toughness = Val}}) -> Val.

%% 转成百分比
to_percentage(Num) ->
    Num / ?BASE_DATA.

