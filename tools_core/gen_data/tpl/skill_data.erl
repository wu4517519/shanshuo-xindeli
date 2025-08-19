%%----------------------------------------------------
% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(skill_data).
-export([
        check_skill_data/0,
        check_skill_data_id/1,
        check_skill_data_normal/2,
        check_skill_data_active/2,
        check_skill_data_passive/2,
        get_skill/1,
        get_effect/1,
        get_buff/1,
        get_buff_pro/1,
        get_skill_id_by_group/2
]).
-include("common.hrl").
-include("skill.hrl").

check_skill_data() ->
    check_skill_id_repeat(list_ids(), #{}),
    [check_skill_data_id(Id) || Id <- list_ids()].
check_skill_data_id(Id) ->
    case is_check_data({skill, Id}) of 
        true ->
            case skill_data:get_skill(Id) of 
                #skill_data{effect_list = EffList, type = Type} ->
                    [check_skill_data_eff(EId, Id, Type) || EId <- EffList];
                _ -> pass 
            end;
        _ -> pass 
    end.
check_skill_id_repeat([], IdMap) ->
    IdMap;
check_skill_id_repeat([Id | T], IdMap) ->
    case maps:get(Id, IdMap, 0) of 
        0 -> check_skill_id_repeat(T, maps:put(Id, 1, IdMap));
        _ -> 
            ?DATA_ERR("技能ID重复了:~w", [Id]),
            check_skill_id_repeat(T, IdMap)
    end.
check_skill_data_eff(Id, SkillId, SkillType) ->
    case is_check_data({skill_eff, Id}) of 
        true ->
            case skill_data:get_effect(Id) of 
                %% #effect_data{effect_type = hurt} when SkillType =:= passive_skill ->
                %%     ?DATA_ERR("被动技能~w====~w的效果类型为hurt", [SkillId, Id]);
                #effect_data{passive_effect = Passive, effect_type = hurt} when Passive =/= none ->
                    ?DATA_ERR("被动技能====~w的效果类型为hurt", [Id]);
                _ -> skip 
            end,
            case skill_data:get_effect(Id) of 
                #effect_data{effect_param = Params = [_ | _]} ->
                    case lists:keyfind(buff, 1, Params) of 
                        {buff, Buffs = [_ | _]} ->
                            [check_buff_data(BuffId) || BuffId <- Buffs];
                        {buff, BuffId} -> 
                            check_buff_data(BuffId);
                        _ -> pass 
                    end,
                    case lists:keyfind(self_buff, 1, Params) of 
                        {self_buff, Buffs1 = [_ | _]} ->
                            [check_buff_data(BuffId) || BuffId <- Buffs1];
                        {self_buff, BuffId1} -> 
                            check_buff_data(BuffId1);
                        _ -> pass 
                    end,
                    case lists:keyfind(target_to_self_buff, 1, Params) of 
                        {target_to_self_buff, Buffs2 = [_ | _]} ->
                            [check_buff_data(BuffId2) || BuffId2 <- Buffs2];
                        {target_to_self_buff, BuffId2} -> 
                            check_buff_data(BuffId2);
                        _ -> pass 
                    end;
                _ -> pass 
            end;
        _ -> pass 
    end.

is_check_data(Key) ->
    Map = get(check_info),
    put(check_info, maps:put(Key, 1, Map)),
    maps:get(Key, Map, 0) =:= 0.

check_buff_data(BuffId) ->
    case skill_data:get_buff(BuffId) of 
        #combat_buff_data{join_type = use_by_pro} ->
            skill_data:get_buff_pro(BuffId);
        _ -> pass 
    end.
    
check_skill_data_normal([], From) ->
    ?DATA_ERR("[~w]没有配置普攻技能", [From]);
check_skill_data_normal([SkillId | T], From) ->
    case skill_data:get_skill(SkillId) of
        #skill_data{is_normal_skill = ?true} -> true;
        _ -> check_skill_data_normal(T, From) 
    end.

check_skill_data_active(SkillId, From) ->
    case is_check_data({skill_active, SkillId}) of 
        true ->
            case skill_data:get_skill(SkillId) of 
                #skill_data{type = active_skill} -> pass;
                #skill_data{} ->
                    ?DATA_ERR("不是主动技能:~w ~w", [SkillId, From]);
                _ -> pass 
            end;
        _ -> pass 
    end.

check_skill_data_passive(SkillId, From) ->
    case is_check_data({skill_passive, SkillId}) of 
        true ->
            case skill_data:get_skill(SkillId) of 
                #skill_data{type = passive_skill} -> pass;
                #skill_data{} ->
                    ?DATA_ERR("不是被动技能:~w ~w", [SkillId, From]);
                _ -> pass 
            end;
        _ -> pass
    end.

list_ids() ->
    lists:concat([
        skill_part1_data:list_ids()
        ,skill_part2_data:list_ids()
        ,skill_part3_data:list_ids()
        ,skill_part4_data:list_ids()
        ,skill_part5_data:list_ids()
        ,skill_part6_data:list_ids()
    ]).

get_skill(SkillId) ->
    case skill_part1_data:get_skill(SkillId) of 
        undefined ->
            case skill_part2_data:get_skill(SkillId) of 
                undefined ->
                    case skill_part3_data:get_skill(SkillId) of
                        undefined -> 
                            case skill_part4_data:get_skill(SkillId) of 
                                undefined -> 
                                    case skill_part5_data:get_skill(SkillId) of 
                                        undefined -> skill_part6_data:get_skill(SkillId);
                                        Ret -> Ret 
                                    end;
                                Ret -> Ret 
                            end;
                        Ret -> Ret 
                    end;
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_effect(EffectId) ->
    case skill_part1_data:get_effect(EffectId) of 
        undefined ->
            case skill_part2_data:get_effect(EffectId) of 
                undefined ->
                    case skill_part3_data:get_effect(EffectId) of
                        undefined -> 
                            case skill_part4_data:get_effect(EffectId) of 
                                undefined ->  
                                    case skill_part5_data:get_effect(EffectId) of 
                                        undefined ->  skill_part6_data:get_effect(EffectId);
                                        Ret -> Ret 
                                    end;
                                Ret -> Ret 
                            end;
                        Ret -> Ret 
                    end;
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_skill_id_by_group(SkillId, Lev) ->
    case skill_part1_data:get_skill_id_by_group(SkillId, Lev) of 
        undefined ->
            case skill_part2_data:get_skill_id_by_group(SkillId, Lev) of 
                undefined ->
                    case skill_part3_data:get_skill_id_by_group(SkillId, Lev) of
                        undefined -> 
                            case skill_part4_data:get_skill_id_by_group(SkillId, Lev) of
                                undefined -> 
                                    case skill_part5_data:get_skill_id_by_group(SkillId, Lev) of
                                        undefined -> skill_part6_data:get_skill_id_by_group(SkillId, Lev);
                                        Ret -> Ret 
                                    end;
                                Ret -> Ret 
                            end;
                        Ret -> Ret 
                    end;
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

{{get_buff}}
get_buff(_Info)-> ?DATA_ERR("get_buff_data_not_exist===>~w", [_Info]), undefined.

{{get_buff_pro}}
get_buff_pro(_Info)-> ?DATA_ERR("get_buff_pro_data_not_exist===>~w", [_Info]), undefined.

