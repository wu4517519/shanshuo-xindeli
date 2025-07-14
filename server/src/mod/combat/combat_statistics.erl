%%----------------------------------------------------
%% 战斗结算
%%----------------------------------------------------
-module(combat_statistics).
-export([
    add_hurt/3
    ,add_curt/3
    ,get_statistics/0
    ,add_group_hurt/2
    ,get_partner_hurt_statistics/1
    ,get_partner_curt_statistics/1
    ,get_total_hurt/1
    ,sync/1
    ,dead_partner_when_end/0 
    ,get_stat_info/1
    ,get_all_partner_statistics/0
    ,acc_fire_buff_num/3
    ,is_balance/0
    ]).

-include("combat.hrl").

%% @doc 获取伙伴的治疗数据
-spec get_partner_curt_statistics(?COMBAT_GROUP_A | ?COMBAT_GROUP_B) -> [{PartnerId::integer(), Hurt::integer()}].
get_partner_curt_statistics(Group) ->
    PosList = case Group of
                  ?COMBAT_GROUP_A -> combat_dict:all_a();
                  ?COMBAT_GROUP_B -> combat_dict:all_b()
              end,
    AllObjects = [combat_dict:object(Pos)|| Pos <- PosList],
    [{PartnerId, combat_dict:get_curt(Pos)} || #fight_object{object_id = PartnerId, pos = Pos} <- AllObjects].

%% @doc 获取伙伴的伤害数据
-spec get_partner_hurt_statistics(?COMBAT_GROUP_A | ?COMBAT_GROUP_B) -> [{PartnerId::integer(), Hurt::integer()}].
get_partner_hurt_statistics(Group) ->
    PosList = case Group of
                  ?COMBAT_GROUP_A -> combat_dict:all_a();
                  ?COMBAT_GROUP_B -> combat_dict:all_b()
              end,
    AllObjects = [combat_dict:object(Pos)|| Pos <- PosList],
    [{PartnerId, combat_dict:get_hurt(Pos)} || #fight_object{object_id = PartnerId, pos = Pos} <- AllObjects].

get_total_hurt(Group) ->
    lists:sum([Hurt || {_, Hurt} <- get_partner_hurt_statistics(Group)]).

%% @doc 全部伤害 & 治疗统计
-spec get_all_partner_statistics() -> [{PartnerId::integer(), Hurt::integer()}].
get_all_partner_statistics() ->
    do_get_all_partner_statistics([?COMBAT_GROUP_A, ?COMBAT_GROUP_B], []).
do_get_all_partner_statistics([], L) -> L;
do_get_all_partner_statistics([Group | Other], L) ->
    PosList = case Group of
                  ?COMBAT_GROUP_A -> combat_dict:all_a();
                  ?COMBAT_GROUP_B -> combat_dict:all_b()
              end,
    AllObjects = [combat_dict:object(Pos)|| Pos <- PosList],
    List = [to_partner_hurt(FO) || FO <- AllObjects],
    do_get_all_partner_statistics(Other, [{Group, List} | L]).

to_partner_hurt(#fight_object{extra_data = ExtraData, master_id = MasterId, object_id = Id, object_bid = PartnerBId, star = Star, lev = Lev, camp_type = CampType, pos = Pos}) ->
    #partner_hurt{
        master_id = MasterId
        ,id = Id
        ,bid = PartnerBId
        ,star = Star
        ,lev = Lev
        ,camp_type = CampType
        ,dps = combat_dict:get_hurt(Pos)
        ,cure = combat_dict:get_curt(Pos)
        ,ext_data = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)}]
        ,be_hurt = combat_dict:get_be_hurt(Pos)
    }.

%% @doc 统计灼烧buff叠加层数上限
-spec acc_fire_buff_num(pos_integer(), integer(), list()) -> [{PartnerId::integer(), Hurt::integer()}].
acc_fire_buff_num(Pos, 3, BuffLists) ->
    Fun = fun(#combat_buff{bid = Bid}, Acc) ->
        case skill_data:get_buff(Bid) of
            #combat_buff_data{dot_type = 3} -> Acc+1;
            _ -> Acc
        end
          end,
    Num = lists:foldl(Fun, 0, BuffLists),
    case combat_target:is_a(Pos) of
        true -> combat_dict:put_a_fire_buff_num(Num);
        _ -> combat_dict:put_b_fire_buff_num(Num)
    end;
acc_fire_buff_num(_Pos, _Type, _BuffLists) -> ok.

%% TODO: 召唤物不统计
%% 统计伤害
add_hurt(Pos, TPos, Hurt) ->
    case need_to_save() of
        true ->
            OriHurt = combat_dict:get_hurt(Pos),
            combat_dict:save_hurt(Pos, OriHurt + Hurt),
            BeHurt = combat_dict:get_be_hurt(TPos),
            combat_dict:save_be_hurt(TPos, BeHurt + Hurt);
        false -> pass
    end.

%% 统计治疗量
add_curt(Pos, _TPos, Curt) ->
    case need_to_save() of
        true ->
            OriCurt = combat_dict:get_curt(Pos),
            combat_dict:save_curt(Pos, OriCurt + Curt);
        false -> pass
    end.

%% Pos是受到伤害的那一边
add_group_hurt(Pos, Hurt) when Hurt < 0 ->
    case combat_target:is_b(Pos) of
        true ->
            add_a_group_boss_hurt(Pos, -Hurt),
            combat_dict:save_a_group_hurt(-Hurt);
        false -> pass
    end;
add_group_hurt(_Pos, _Hurt) ->
    ok.

%% 计算对BOSS造成的伤害
add_a_group_boss_hurt(Pos, Hurt) ->
    case combat_target:is_boss(Pos) of
        true ->
            combat_dict:save_a_group_boss_hurt(Hurt);
        _ -> pass 
    end.

%% @doc 获取统计信息
-spec get_statistics() -> [{Pos::integer(), Group::integer(), Hurt::integer(), Curt::integer()}].

get_statistics() ->
    case need_to_save() of
        true ->
            A = [{Pos, ?COMBAT_GROUP_A, combat_dict:get_hurt(Pos), combat_dict:get_curt(Pos)}||Pos <- combat_dict:all_a()],
            B = [{Pos, ?COMBAT_GROUP_B, combat_dict:get_hurt(Pos), combat_dict:get_curt(Pos)}||Pos <- combat_dict:all_b()],
            A ++ B;
        false ->
            []
    end.

%% 战斗结束的时候，统计己方死亡的伙伴id
dead_partner_when_end() ->
    Fun = fun(Pos) ->
        case combat_dict:object(Pos) of
            #fight_object{object_id = ObjectId, master_id = MasterId, owner_id = OwnerId, hp = Hp} when Hp =< 0 andalso MasterId =:= OwnerId ->
                {true, ObjectId};
            _ -> false
        end
    end,
    lists:filtermap(Fun, combat_dict:all_a()).

%% 获取统计信息
get_stat_info(Group) ->
    Fun = fun(Pos) ->
        case combat_dict:object(Pos) of
            #fight_object{master_id = MasterId, extra_data = ExtraData, star = Star, buff_list = BuffList, power = Power, lev = Lev, object_name = ObjName, object_type = ObjectType, object_id = ObjectId, object_bid = ObjectBid, hp = Hp, hp_max = HpMax, is_boss = IsBoss} ->
                {true, #{pos => Pos, extra_data => ExtraData, object_name => ObjName, buff_list => BuffList, master_id => MasterId,
                    star => Star, power => Power, lev => Lev, object_id => ObjectId, object_bid => ObjectBid, object_type => ObjectType,
                    hp => Hp, hp_max => HpMax, hurt => combat_dict:get_hurt(Pos), curt => combat_dict:get_curt(Pos), be_hurt => combat_dict:get_be_hurt(Pos),
                    is_boss => IsBoss}};
            _ -> false
        end
    end,
    PosList = util:if_true(Group =:= ?COMBAT_GROUP_A, combat_dict:all_a(), combat_dict:all_b()),
    lists:filtermap(Fun, PosList).

%% @doc 气血同步
sync(#combat{type = ?COMBAT_TYPE_WORLD_BOSS, combat_roles = [#combat_role{pid = RolePid}]}) ->
    role:apply(async, RolePid, {world_boss, apply_sync_hurt, [{self(), combat_dict:a_group_boss_hurt()}]});
sync(_Combat) -> ok.

%% @doc 结算时判断本场战斗是否启用了天平模式
is_balance() ->
    CombatType = combat_dict:combat_type(),
    case combat_type_data:is_use_balance_mode(CombatType) of
        0 -> ?false;
        Type ->
            ActionCount = combat_dict:action_count(),
            case combat_type_data:get_balance_attr({Type, ActionCount}) of
                [_|_] -> ?true;
                _ -> ?false
            end
    end.

need_to_save() ->
    CombatType = combat_dict:combat_type(),
    need_to_save(CombatType).

need_to_save(_CombatType) -> true.
