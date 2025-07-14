%%----------------------------------------------------
%% 个推仓检礼包--触发部分
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(gift_trigger).
-export([
    fire/3
]).
-include("common.hrl").
-include("role.hrl").
-include("personal_push.hrl").
-include("charge.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("item.hrl").


check_open(Role) ->
    Now = date:unixtime(),
    Time1 = holiday_role:parse_time(personal_push_data:get_const(start_time), Role),
    Time2 = holiday_role:parse_time(personal_push_data:get_const(end_time), Role),
    case role_misc:check_open_cond(personal_push_data:get_const(open_cond), Role) of
        true ->
            case Now >= Time1 andalso Now =< Time2  of
                true ->
                    true;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%% @doc 触发
fire(Role, Type, Ext) ->
    case check_open(Role) of
        true ->
            CondList = [Trigger || Trigger <- personal_push_data:get_trigger_list(), element(1, Trigger) =:= Type],
            case do_fire(CondList, Ext, Role) of
                {true, Cond} ->
                    personal_push_gift:calc_push_gift(Role, Cond);
                _ ->
                    Role
            end;
        _ ->
            Role
    end.

do_fire([], _Ext, _Role) ->
    false;
do_fire([Cond | Rest], Ext, Role) ->
    case check_cond(Cond, Ext, Role) of
        true ->
            {true, Cond};
        _ ->
            do_fire(Rest, Ext, Role)
    end;
do_fire(Cond, _Ext, Role) ->
    ?ERR("[~ts]触发条件配置出错[~w]", [Role#role.name, Cond]),
    false.

check_cond({lev_equal, Val}, _Ext, #role{lev = Lev}) ->
    case Lev =:= Val of
        true ->
            true;
        _ ->
            false
    end;
check_cond({hero_upstar_every, Val}, _Ext, Role = #role{}) ->
    Count = var:get_var(Role, other, ?var_other_upstar_count, 0),
    case (Count rem Val) =:= 0 of
        true ->
            true;
        _ ->
            false
    end;
check_cond({arena_victory_count, Val}, _Ext, Role = #role{}) ->
    Count = var:get_var(Role, other, ?var_other_arena_win_count, 0),
    case (Count rem Val) =:= 0 of
        true ->
            true;
        _ ->
            false
    end;
check_cond({tower_pass, Val}, _Ext, Role = #role{}) ->
    case star_tower:tower(Role) =:= Val of
        true ->
            true;
        _ ->
            false
    end;
check_cond({tower_loss_every, Val}, _Ext, Role = #role{}) ->
    Count = var:get_var(Role, other, ?var_other_tower_loss_count, 0),
    case (Count rem Val) =:= 0 of
        true ->
            true;
        _ ->
            false
    end;
check_cond({endless_pass_every, Val}, Ext, _Role = #role{}) ->
    MaxId = list_util:keyfind(?endless_first_win_max_id, Ext, 0),
    case (MaxId rem Val) =:= 0 of
        true ->
            true;
        _ ->
            false
    end;
check_cond({main_chapter_pass, Val}, Ext, _Role = #role{}) ->
    ChapterId = list_util:keyfind(?dungeon_pass_chapter, Ext, 0),
    case ChapterId =:= Val of
        true ->
            true;
        _ ->
            false
    end;
check_cond({star, Val}, Ext, _Role = #role{}) ->
    Star = list_util:keyfind(?get_partner_star, Ext, 0),
    case Star =:= Val of
        true ->
            true;
        _ ->
            false
    end;
check_cond({eletemple_pass, TypeId, GuardId}, Ext, _Role = #role{}) ->
    Type = list_util:keyfind(?element_type_id, Ext, 0),
    Guard = list_util:keyfind(?element_guard_id, Ext, 0),
    case Type =:= TypeId andalso Guard =:= GuardId of
        true ->
            true;
        _ ->
            false
    end;
check_cond({heaven_chapter_pass, Val}, Ext, _Role = #role{}) ->
    Id = list_util:keyfind(?heaven_chapter_pass, Ext, 0),
    case Id =:= Val of
        true ->
            true;
        _ ->
            false
    end;
check_cond({get_rune_lev, Val}, Ext, _Role = #role{}) ->
    ItemInfo = list_util:keyfind(?artifact_item, Ext, 0),
    GainFlag = list_util:keyfind(?gain_flag, Ext, 0),
    Flag = lists:member(GainFlag, ?not_fire_gain_flag_list),
    QualityH =
        case ItemInfo of
            [{BaseId, _, _} | _] ->
                case item_data:get(BaseId) of
                    #item_base{type = ?item_type_partner_artiface, quality = Quality} ->
                        Quality;
                    _ ->
                        0
                end;
            [#item{type = ?item_type_partner_artiface, quality = Quality} | _] ->
                Quality;
            _ ->
                0
        end,
    case QualityH =:= Val andalso Flag =:= false of
        true ->
            true;
        _ ->
            false
    end;
check_cond({rune_recoin_every, Val}, _Ext, Role = #role{}) ->
    Count = var:get_var(Role, other, ?var_other_artifact_ref_count, 0),
    case (Count rem Val) =:= 0 of
        true ->
            true;
        _ ->
            false
    end;
check_cond({holy_eqm, StarV, QualityV}, Ext, _Role = #role{}) ->
    ItemInfo = list_util:keyfind(?holy_eqm_item, Ext, 0),
    GainFlag = list_util:keyfind(?gain_flag, Ext, 0),
    Flag = lists:member(GainFlag, ?not_fire_gain_flag_list),
    {StarH, QualityH} =
    case ItemInfo of
        [{BaseId, _, _} | _] ->
            case item_data:get(BaseId) of
                #item_base{type = Type} ->
                    case lists:member(Type, ?all_partner_holy_eqm_type) of
                        true ->
                            case partner_holy_eqm_data:get_rand_attr_group(BaseId) of
                                {Quality, _} ->
                                    case item_data:get_star_jie(BaseId) of
                                        {Star, _} ->
                                            {Star, Quality};
                                        _ ->
                                            {0, Quality}
                                    end;
                                _ ->
                                    {0, 0}
                            end;
                        _ ->
                            {0, 0}
                    end;
                _ ->
                    {0, 0}
            end;
        [#item{type = Type, base_id = BaseId} | _] ->
            case lists:member(Type, ?all_partner_holy_eqm_type) of
                true ->
                    case partner_holy_eqm_data:get_rand_attr_group(BaseId) of
                        {Quality, _} ->
                            case item_data:get_star_jie(BaseId) of
                                {Star, _} ->
                                    {Star, Quality};
                                _ ->
                                    {0, Quality}
                            end;
                        _ ->
                            {0, 0}
                    end;
                _ ->
                    {0, 0}
            end;
        _ ->
            {0, 0}
    end,
    case StarH =:= StarV andalso QualityH =:= QualityV andalso Flag =:= false of
        true ->
            true;
        _ ->
            false
    end;
check_cond(Cond, _Ext, Role) ->
    ?ERR("[~ts]触发条件配置出错[~w]", [Role#role.name, Cond]),
    false.

