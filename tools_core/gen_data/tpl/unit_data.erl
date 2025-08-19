%%----------------------------------------------------
% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(unit_data).
-export([
         check_unit_data/0,
         check_unit_data_id_scene/1,
         get/1,
         get_attr/1,
         get_active_skills/1,
         get_passive_skills/1,
         get_skill_show/1,
         get_monsters/1,
         get_attr_mode/1,
         get_multi_wave/1,
         get_combat_map/1,
         get_skill_order/1,
         get_mon_ai/1,
         get_attr_by_lev/2
]).
-include("common.hrl").
-include("unit.hrl").
-include("attr.hrl").

check_unit_data() ->
    [check_unit_data_id(Id) || Id <- all_ids()].
check_unit_data_id(Id) ->
    case unit_data:get_monsters(Id) of 
        [_ | _] ->
            check_unit_data_id_scene(Id);
        _ -> 
            case unit_data:get_attr(Id) of 
                #attr{atk = Atk} when Atk > 0 ->
                    check_unit_data_id_combat(Id);
                _ -> pass 
            end
    end.
check_unit_data_id_scene(Id) ->
    case is_check_data({unit_id_scene, Id}) of 
        true ->
            case unit_data:get(Id) of 
                #unit_data{} ->
                    [check_unit_data_id_combat(Id1) || Id1 <- unit_data:get_monsters(Id), Id1 > 0];
                _ ->
                    ok 
            end;
        _ -> pass 
    end.
check_unit_data_id_combat(Id) ->
    case is_check_data({unit_id_combat, Id}) of 
        true ->
            case unit_data:get(Id) of 
                #unit_data{} ->
                    Attr = case unit_data:get_attr_mode(Id) of
                               0 -> unit_data:get_attr(Id);
                               {lev, ModeId, _} ->
                                   unit_data:get_attr_by_lev(ModeId, 1);
                               ModeId ->
                                   unit_data:get_attr_by_lev(ModeId, 1)
                           end,
                    case Attr of 
                        #attr{hp_max = 0} -> ?DATA_ERR("unit_id ~w, hp_max:0", [Id]);
                        _ -> pass 
                    end,
                    case unit_data:get_skill_order(Id) of 
                        L1 = [_ | _] ->
                            [skill_data:check_skill_data_active(SkillId, {unit_data_skill_order, Id}) || SkillId <- L1];
                        _ -> pass 
                    end,
                    skill_data:check_skill_data_normal(unit_data:get_active_skills(Id), {unit_data_id, Id}),
                    [skill_data:check_skill_data_active(SkillId, {unit_data_active_skill, Id}) || SkillId <- unit_data:get_active_skills(Id)],
                    [skill_data:check_skill_data_passive(SkillId, {unit_data_passive_skill, Id}) || SkillId <- unit_data:get_passive_skills(Id)];
                _ -> pass 
            end;
        _ -> pass 
    end.

is_check_data(Key) ->
    Map = erlang:get(check_info),
    put(check_info, maps:put(Key, 1, Map)),
    maps:get(Key, Map, 0) =:= 0.

all_ids() ->
    lists:concat([
        list_ids0()
        ,unit_part1_data:all_ids()
        ,unit_part2_data:all_ids()
        ,unit_part3_data:all_ids()
    ]).

list_ids0() -> [{{all_ids0}}].

{{get}}
get(UnitId) ->
    case unit_part1_data:get(UnitId) of 
        undefined ->
            case unit_part2_data:get(UnitId) of 
                undefined -> unit_part3_data:get(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_attr(UnitId) ->
    case unit_part1_data:get_attr(UnitId) of 
        undefined ->
            case unit_part2_data:get_attr(UnitId) of 
                undefined -> unit_part3_data:get_attr(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_active_skills(UnitId) ->
    case unit_part1_data:get_active_skills(UnitId) of 
        [] ->
            case unit_part2_data:get_active_skills(UnitId) of 
                [] -> unit_part3_data:get_active_skills(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_passive_skills(UnitId) ->
    case unit_part1_data:get_passive_skills(UnitId) of 
        [] ->
            case unit_part2_data:get_passive_skills(UnitId) of 
                [] -> unit_part3_data:get_passive_skills(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_skill_show(UnitId) ->
    case unit_part1_data:get_skill_show(UnitId) of 
        [] ->
            case unit_part2_data:get_skill_show(UnitId) of 
                [] -> unit_part3_data:get_skill_show(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_monsters(UnitId) ->
    case unit_part1_data:get_monsters(UnitId) of 
        undefined ->
            case unit_part2_data:get_monsters(UnitId) of 
                undefined -> unit_part3_data:get_monsters(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_attr_mode(UnitId) ->
    case unit_part1_data:get_attr_mode(UnitId) of 
        0 ->
            case unit_part2_data:get_attr_mode(UnitId) of 
                0 -> unit_part3_data:get_attr_mode(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_multi_wave(UnitId) ->
    case unit_part1_data:get_multi_wave(UnitId) of 
        [] ->
            case unit_part2_data:get_multi_wave(UnitId) of 
                [] -> unit_part3_data:get_multi_wave(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_combat_map(UnitId) ->
    case unit_part1_data:get_combat_map(UnitId) of 
        90001 ->
            case unit_part2_data:get_combat_map(UnitId) of 
                90001 -> unit_part3_data:get_combat_map(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_skill_order(UnitId) ->
    case unit_part1_data:get_skill_order(UnitId) of 
        undefined ->
            case unit_part2_data:get_skill_order(UnitId) of 
                undefined -> unit_part3_data:get_skill_order(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

get_mon_ai(UnitId) ->
    case unit_part1_data:get_mon_ai(UnitId) of 
        undefined ->
            case unit_part2_data:get_mon_ai(UnitId) of 
                undefined -> unit_part3_data:get_mon_ai(UnitId);
                Ret -> Ret 
            end;
        Ret -> Ret 
    end.

{{get_attr_by_lev}}
get_attr_by_lev(Id, Lev) ->
    ?ERR(" get attr by lev error id ~w, lev ~w", [Id, Lev]),
    #attr{}.
