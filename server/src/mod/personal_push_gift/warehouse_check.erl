%%----------------------------------------------------
%% 仓检模块
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(warehouse_check).
-export([
    check/2
]).
-include("common.hrl").
-include("role.hrl").
-include("personal_push.hrl").
-include("partner.hrl").
-include("item.hrl").
-include("sprite.hrl").
-include("recruit.hrl").
-include("assets.hrl").

%% @doc 条件检查(为避免重复计算，计算同一组所需的值后保存在进程字典内)
%% 背包里最高星级前5位英雄的平均星级与当前玩家可到达最大的等级的差值，若差值大于等于x星，则视为缺
check({top_hero_star_check, Diff}, Role) ->
    ValueList = util:get(warehouse_cond_value, []),
    Val =
    case lists:keyfind(top_hero_star_check, 1, ValueList) of
        {_, Val1} ->
            Val1;
        _ ->
            %% 星级前N的英雄平均星级
            AvgStar2 = trunc(lists:sum([Star || #partner{star = Star} <- partner_lib:get_max_partner(Role, 5)])/5),
            %% 当前可开启的最大星级
            MaxStar2 = case partner:check_star_limit(Role, 11) of
                           true ->
                               case partner:check_star_limit(Role, 12) of
                                   true ->
                                       case partner:check_star_limit(Role, 13) of
                                           true ->
                                               13;
                                           _ ->
                                               12
                                       end;
                                   _ ->
                                       11
                               end;
                           _ ->
                               10
                       end,
            Val2 =  max(0, (MaxStar2 - AvgStar2)),
            NewValueList = lists:keystore(top_hero_star_check, 1, ValueList, {top_hero_star_check, Val2}),
            put(warehouse_cond_value, NewValueList),
            Val2
    end,

    case Val >= Diff of
        true ->
            true;
        _ ->
            false
    end;
%% 玩家拥有的指定item数小于等于x，则视为缺
check({item_check, 1, Num}, #role{assets = #assets{coin = Coin}}) ->
    ValueList = util:get(warehouse_cond_value, []),
    HasNum =
        case lists:keyfind({item_check, 1}, 1, ValueList) of
            {_, HasNum1} ->
                HasNum1;
            _ ->
                NewValueList = lists:keystore({item_check, 1}, 1, ValueList, {{item_check, 1}, Coin}),
                put(warehouse_cond_value, NewValueList),
                Coin
        end,

    case HasNum =< Num of
        true ->
            true;
        _ ->
            false
    end;
%% 玩家拥有的指定item数小于等于x，则视为缺
check({item_check, 22, Num}, #role{assets = #assets{hero_exp = Exp}}) ->
    ValueList = util:get(warehouse_cond_value, []),
    HasNum =
        case lists:keyfind({item_check, 22}, 1, ValueList) of
            {_, HasNum1} ->
                HasNum1;
            _ ->
                NewValueList = lists:keystore({item_check, 22}, 1, ValueList, {{item_check, 22}, Exp}),
                put(warehouse_cond_value, NewValueList),
                Exp
        end,

    case HasNum =< Num of
        true ->
            true;
        _ ->
            false
    end;
%% 玩家拥有的指定item数小于等于x，则视为缺
check({item_check, ItemId, Num}, Role) ->
    ValueList = util:get(warehouse_cond_value, []),
    HasNum =
        case lists:keyfind({item_check, ItemId}, 1, ValueList) of
            {_, HasNum1} ->
                HasNum1;
            _ ->
                {_, HasNum2} = package:count(by_base_id, ItemId, Role#role.p_bag),
                NewValueList = lists:keystore({item_check, ItemId}, 1, ValueList, {{item_check, ItemId}, HasNum2}),
                put(warehouse_cond_value, NewValueList),
                HasNum2
        end,

    case HasNum =< Num of
        true ->
            true;
        _ ->
            false
    end;
%% 检测背包中战力排名前5的英雄，当前穿戴装备的平均阶级小于等于x的视为缺（没穿戴的槽位当0计算），则视为缺
check({eqm_check, Diff}, #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    ValueList = util:get(warehouse_cond_value, []),
    AvgJie =
        case lists:keyfind(eqm_check, 1, ValueList) of
            {_, AvgJie1} ->
                AvgJie1;
            _ ->
                %% 战力前五的英雄
                PList1 = lists:sublist(list_util:keyresort(#partner.power, PartnerList), 5),
                %% 获取装备的平均品阶
                EqmList = lists:flatten([Eqm || #partner{eqm = Eqm} <- PList1]),
                AllItemBase = [item_data:get(BaseId) || #item{base_id = BaseId} <- EqmList],
                AvgJie2 = trunc(lists:sum([Jie || I = #item_base{eqm_jie = Jie} <- AllItemBase, is_record(I, item_base)])/max(1, (length(PList1)) * 4)),
                NewValueList = lists:keystore(eqm_check, 1, ValueList, {eqm_check, AvgJie2}),
                put(warehouse_cond_value, NewValueList),
                AvgJie2
        end,

    case AvgJie =< Diff of
        true ->
            true;
        _ ->
            false
    end;
%% 检测背包中战力前5的英雄，已经开启但未穿戴彩虹符文或闪烁符文的槽位个数，个数大于等于x则视为缺
check({artifact_check, Diff}, #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    ValueList = util:get(warehouse_cond_value, []),
    Val =
        case lists:keyfind(artifact_check, 1, ValueList) of
            {_, Val1} ->
                Val1;
            _ ->
                %% 战力前五的英雄
                PList1 = lists:sublist(list_util:keyresort(#partner.power, PartnerList), 5),
                {star, NeedStar} = partner_data:get_constant(artifact_two),
                {lev, NeedLev} = partner_data:get_constant(artifact_one),
                Fun = fun(#partner{star = Star, lev = Lev}, Acc) ->
                    if
                        Star >= NeedStar andalso Lev >= NeedLev ->
                            Acc + 2;
                        Star >= NeedStar ->
                            Acc + 1;
                        Lev >= NeedLev ->
                            Acc + 1;
                        true ->
                            Acc
                    end
                end,
                %% 已开启的符文位总数
                AllNum = lists:foldl(Fun, 0, PList1),
                ArtifactList = lists:flatten([Artifacts || #partner{artifacts = Artifacts} <- PList1]),
                %% 装备彩虹或者闪烁的位置
                ItemLength = length([I || {_, I = #item{quality = Quality}} <- ArtifactList, Quality =:= ?quality_orange orelse Quality =:= ?quality_red]),
                Val2 = AllNum - ItemLength,
                NewValueList = lists:keystore(artifact_check, 1, ValueList, {artifact_check, Val2}),
                put(warehouse_cond_value, NewValueList),
                Val2
        end,

    case Val >= Diff of
        true ->
            true;
        _ ->
            false
    end;
%% 检测玩家古树上精灵平均阶级，平均阶级小于等于x则视为缺
check({sprite_check, Diff}, #role{m_sprite_tree = #m_sprite_tree{sprites = Sprites}}) ->
    ValueList = util:get(warehouse_cond_value, []),
    AvgJie =
        case lists:keyfind(sprite_check, 1, ValueList) of
            {_, AvgJie1} ->
                AvgJie1;
            _ ->
                ItemList = [item_data:get(Bid) || {_, Bid} <- Sprites],
                ItemList1 = [Jie || I = #item_base{eqm_jie = Jie} <- ItemList, is_record(I, item_base)],
                AvgJie2 = trunc(lists:sum(ItemList1)/max(1, length(ItemList1))),
                NewValueList = lists:keystore(sprite_check, 1, ValueList, {sprite_check, AvgJie2}),
                put(warehouse_cond_value, NewValueList),
                AvgJie2
        end,

    case AvgJie =< Diff of
        true ->
            true;
        _ ->
            false
    end;
%% 检测玩家背包中战力前5英雄，穿戴的神装存在3缺1则视为缺(写死把凡品和1星的去掉)
check({holy_eqm_3q1_check, Score, Set}, #role{m_recruit = #m_recruit{all_score = AllScore}, partner_bag = #partner_bag{partner_list = PartnerList}}) when AllScore >= Score ->
    ValueList = util:get(warehouse_cond_value, []),
    SetList =
        case lists:keyfind({holy_eqm_3q1_check, Score}, 1, ValueList) of
            {_, SetList1} ->
                SetList1;
            _ ->
                %% 战力前五的英雄
                PList1 = lists:sublist(list_util:keyresort(#partner.power, PartnerList), 5),
                HolyEqmList = [HolyEqm || #partner{holy_eqm = HolyEqm} <- PList1],
                %% 获取所有三缺一的套装类型
                Fun = fun(PartnerHolyEqmList, Acc1) ->
                    %% 获取每个英雄装备的套装列表
                    Fun1 = fun(#item{base_id = Bid, set_id = SId}, Acc) ->
                        case item_data:get_star_jie(Bid) of
                            {Star, _} when Star > 1-> %% 1星以上
                                case partner_holy_eqm_data:get_rand_attr_group(Bid) of
                                    {Quality, _} when Quality > 0 -> %% 凡品以上
                                        [trunc(SId/100) | Acc];
                                    _ ->
                                        Acc
                                end;
                            _ ->
                                Acc
                        end
                    end,
                    SetList = lists:foldl(Fun1, [], PartnerHolyEqmList),
                    %% 判断某个英雄是否装备了三个同套装神装，是则返回套装类型（1-14）
                    Fun2 = fun(SId, AAcc) ->
                        List1 = [SSId || SSId <- SetList, SSId =:= SId],
                        case length(List1) =:= 3 of
                            true ->
                                [SId | AAcc];
                            _ ->
                                AAcc
                        end
                    end,
                    NewAcc1 = lists:foldl(Fun2, Acc1, SetList),
                    lists:usort(NewAcc1)
                end,
                SetList2 = lists:foldl(Fun, [], HolyEqmList),
                NewValueList = lists:keystore({holy_eqm_3q1_check, Score}, 1, ValueList, {{holy_eqm_3q1_check, Score}, SetList2}),
                put(warehouse_cond_value, NewValueList),
                SetList2
        end,

    %% 若该类型在三缺一列表中，则符合
    case lists:member(Set, SetList) of
        true ->
            true;
        _ ->
            false
    end;
%% 检测玩家背包中战力前5英雄，穿戴的神装存在2缺2则视为缺(写死把凡品和1星的去掉)
check({holy_eqm_2q2_check, Score, Set}, #role{m_recruit = #m_recruit{all_score = AllScore}, partner_bag = #partner_bag{partner_list = PartnerList}}) when AllScore >= Score ->
    ValueList = util:get(warehouse_cond_value, []),
    SetList =
        case lists:keyfind({holy_eqm_2q2_check, Score}, 1, ValueList) of
            {_, SetList1} ->
                SetList1;
            _ ->
                %% 战力前五的英雄
                PList1 = lists:sublist(list_util:keyresort(#partner.power, PartnerList), 5),
                HolyEqmList = [HolyEqm || #partner{holy_eqm = HolyEqm} <- PList1],
                %% 获取所有2缺2的套装类型
                Fun = fun(PartnerHolyEqmList, Acc1) ->
                    %% 获取每个英雄装备的套装列表
                    Fun1 = fun(#item{base_id = Bid, set_id = SId}, Acc) ->
                        case item_data:get_star_jie(Bid) of
                            {Star, _} when Star > 1-> %% 1星以上
                                case partner_holy_eqm_data:get_rand_attr_group(Bid) of
                                    {Quality, _} when Quality > 0 -> %% 凡品以上
                                        [trunc(SId/100) | Acc];
                                    _ ->
                                        Acc
                                end;
                            _ ->
                                Acc
                        end
                           end,
                    SetList = lists:foldl(Fun1, [], PartnerHolyEqmList),
                    %% 判断某个英雄是否装备了2个同套装神装，是则返回套装类型（1-14）
                    Fun2 = fun(SId, AAcc) ->
                        List1 = [SSId || SSId <- SetList, SSId =:= SId],
                        case length(List1) =:= 2 of
                            true ->
                                [SId | AAcc];
                            _ ->
                                AAcc
                        end
                           end,
                    NewAcc1 = lists:foldl(Fun2, Acc1, SetList),
                    lists:usort(NewAcc1)
                end,
                SetList2 = lists:foldl(Fun, [], HolyEqmList),
                NewValueList = lists:keystore({holy_eqm_2q2_check, Score}, 1, ValueList, {{holy_eqm_2q2_check, Score}, SetList2}),
                put(warehouse_cond_value, NewValueList),
                SetList2
        end,

    %% 若该类型在2缺2列表中，则符合
    case lists:member(Set, SetList) of
        true ->
            true;
        _ ->
            false
    end;
%% 检测玩家背包中战力前5英雄，穿戴的神装，穿戴的神装平均星级低于x则视为缺（判定时代码写死把凡品和1星的去掉）
check({holy_eqm_check, Star}, #role{partner_bag = #partner_bag{partner_list = PartnerList}}) ->
    ValueList = util:get(warehouse_cond_value, []),
    AvgStar =
        case lists:keyfind(holy_eqm_check, 1, ValueList) of
            {_, AvgStar1} ->
                AvgStar1;
            _ ->
                %% 战力前五的英雄
                PList1 = lists:sublist(list_util:keyresort(#partner.power, PartnerList), 5),
                HolyEqmList = lists:flatten([HolyEqm || #partner{holy_eqm = HolyEqm} <- PList1]),
                %% 总星级
                Fun = fun(#item{base_id = Bid}, Acc) ->
                    case partner_holy_eqm_data:get_rand_attr_group(Bid) of
                        {Quality, _} when Quality > 0 -> %% 凡品以上
                            case item_data:get_star_jie(Bid) of
                                {Star, _} when Star > 1->
                                    Acc + Star;
                                _ ->
                                    Acc
                            end;
                        _ ->
                            Acc
                    end
                end,
                AllStar = lists:foldl(Fun, 0, HolyEqmList),
                AvgStar2 = trunc(AllStar/max(1, (length(PList1)) * 4)),
                NewValueList = lists:keystore(holy_eqm_check, 1, ValueList, {holy_eqm_check, AvgStar2}),
                put(warehouse_cond_value, NewValueList),
                AvgStar2
        end,

    case AvgStar =< Star of
        true ->
            true;
        _ ->
            false
    end;
%% 玩家等级大于等于，则满足条件
check({lev, Val}, #role{lev = Lev}) ->
    ValueList = util:get(warehouse_cond_value, []),
    Lev2 =
        case lists:keyfind(lev, 1, ValueList) of
            {_, Lev1} ->
                Lev1;
            _ ->
                NewValueList = lists:keystore(lev, 1, ValueList, {lev, Lev}),
                put(warehouse_cond_value, NewValueList),
                Lev
        end,
    case Lev2 >= Val of
        true ->
            true;
        _ ->
            false
    end;
check(Cond, Role) ->
    ?ERR("[~ts]仓检条件配置出错[~w]", [Role#role.name, Cond]),
    false.
