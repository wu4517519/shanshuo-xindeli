%%----------------------------------------------------
%% "星命命格"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_natal).
-export([
    dress_natal/3
    ,drop_natal/3
    ,get_fetter/2
    ,natal_star_up/3
    ,natal_lev_up/3
    ,natal_break_up/3
]).
-include("common.hrl").
-include("role.hrl").
-include("star.hrl").
-include("gain.hrl").
-include("package.hrl").
-include("trigger.hrl").
-include("item.hrl").
-include("log.hrl").

%% @doc 命格穿戴
-spec dress_natal(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
dress_natal(Role = #role{p_bag = #package{items = Items}}, SetId, 0) ->
    case star:get_star(Role, SetId) of
        false -> {false, ?T("该星命未激活")};
        Star = #star{natals = Natals} ->
            {NewNatals, GL} = get_max_item(Items, Natals, SetId),
            case GL == [] of
                true ->
                    {false, ?T("没有可替换的命格")};
                _ ->
                    case role_gain:do(Role, GL) of
                        {ok, NRole} ->
                            log:log_gain(GL, Role, NRole, ?log_star, util:fbin("一键穿戴命格:set_id:~w", [SetId])),
                            NRole2 = star_lib:cal_star(NRole, Star#star{natals = NewNatals}),
                            NRole3 = role_trigger:fire(#evt_star_natal{}, NRole2),
                            NewRole = partner_lib:ref_partner_by_type(NRole3, [], get_fetter(Role, SetId)),
                            rank_listener:handle(days_star, NewRole, 1),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("穿戴失败")}
                    end
            end
    end;
dress_natal(Role, SetId, ItemId) ->
    case can_dress(Role, SetId, ItemId) of
        {false, Msg} -> {false, Msg};
        {ok, I = #item{ type = Type, set_id = SetId}, Star = #star{natals = Natals}} ->
            Loss = [#loss{label = item_id, flag = dress_natal, val = [{ItemId, 1}]}],
            Gain =
                case lists:keyfind(Type, #item.type, Natals) of
                    false ->
                        [];
                    OldItem = #item{} ->
                        [#gain{label = items, val = [OldItem]}]
                end,
            case role_gain:do(Role, Loss ++ Gain) of
                {ok, NRole} ->
                    log:log_gain(Loss ++ Gain, Role, NRole, ?log_star, util:fbin("穿戴命格:set_id:~w", [SetId])),
                    NewNatals = lists:keystore(Type, #item.type, Natals, I),
                    NRole2 = star_lib:cal_star(NRole, Star#star{natals = NewNatals}),
                    NRole3 = role_trigger:fire(#evt_star_natal{}, NRole2),
                    NewRole = partner_lib:ref_partner_by_type(NRole3, [], get_fetter(NRole3, SetId)),
                    rank_listener:handle(days_star, NewRole, 1),
                    {ok, NewRole};
                _ ->
                    {false, ?T("穿戴失败")}
            end;
        _ ->
            {false, ?T("不是该套装命格, 无法穿戴")}
    end.
%% 取一键穿戴选择的装备
get_max_item(ItemsT, Natals, SetId) ->
    Items = [I|| I = #item{set_id = SetIdT} <- ItemsT, SetIdT == SetId],
    get_max_item(?all_star_natal_type, Items, Natals, [], []).
get_max_item([], _Items, Natals, Del, Add) ->
    Loss =
    case Del == [] of
        true -> [];
        _ ->
            [#loss{label = item_id, flag = dress_natal, val = [{Id, 1}||#item{id = Id}<-Del]}]
    end,
    Gain =
    case Add == [] of
        true -> [];
        _ ->
            [#gain{label = items, val = Add}]
    end,
    {Natals, Loss ++ Gain};
get_max_item([Type|Other], Items, Natals, L1, L2) ->
    AllTypeItems = [I||I = #item{type = TypeT} <- Items, TypeT == Type],
    {OldQuality, OldEnchant, OldBreak, OldStarLev} =
    case lists:keyfind(Type, #item.type, Natals) of
        false -> {0, 0, 0, 0};
        #item{quality = Q, enchant = E, break_count = BreakCount, star_lev = StarLev} -> {Q, E, BreakCount, StarLev}
    end,
    case lists:reverse(lists:keysort(#item.quality, AllTypeItems)) of
        [Item = #item{quality = Quality, enchant = NewEnchant, break_count = NewBreak}|_] when Quality > OldQuality ->
            NewItem = Item#item{enchant = max(OldEnchant, NewEnchant), break_count = max(NewBreak, OldBreak)},
            NewL2 =
                case lists:keyfind(Type, #item.type, Natals) of
                    false -> L2;
                    T ->
                        [T#item{enchant = min(OldEnchant, NewEnchant), break_count = min(NewBreak, OldBreak)} | L2]
                end,
            NewNatals = lists:keystore(Type, #item.type, Natals, NewItem),
            get_max_item(Other, Items, NewNatals, [Item|L1], NewL2);
        [Item = #item{quality = OldQuality, enchant = NewEnchant, break_count = NewBreak, star_lev = StarLevT}|_] when StarLevT > OldStarLev ->
            NewItem = Item#item{enchant = max(OldEnchant, NewEnchant), break_count = max(NewBreak, OldBreak)},
            NewL2 =
                case lists:keyfind(Type, #item.type, Natals) of
                    false -> L2;
                    T ->
                        [T#item{enchant = min(OldEnchant, NewEnchant), break_count = min(NewBreak, OldBreak)} | L2]
                end,
            NewNatals = lists:keystore(Type, #item.type, Natals, NewItem),
            get_max_item(Other, Items, NewNatals, [Item|L1], NewL2);
        _ ->
            get_max_item(Other, Items, Natals, L1, L2)
    end.

%% @doc 命格卸下
-spec drop_natal(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
drop_natal(Role, SetId, 0) ->
    case star:get_star(Role, SetId) of
        false -> {false, ?T("该星命未激活")};
        Star = #star{natals = Natals} ->
            GL = [#gain{label = items, val = Natals}],
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    NRole2 = star_lib:cal_star(NRole, Star#star{natals = []}),
                    NRole3 = role_trigger:fire(#evt_star_natal{}, NRole2),
                    NewRole = partner_lib:ref_partner_by_type(NRole3, [], get_fetter(Role, SetId)),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end
    end;
drop_natal(Role, SetId, ItemId) ->
    case check_drop_natal(Role, SetId, ItemId) of
        {false, Msg} ->
            {false, Msg};
        {ok, I = #item{}, NStar} ->
            GL = [#gain{label = items, val = [I]}],
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    NRole2 = star_lib:cal_star(NRole, NStar),
                    NRole3 = role_trigger:fire(#evt_star_natal{}, NRole2),
                    NewRole = partner_lib:ref_partner_by_type(NRole3, [], get_fetter(Role, SetId)),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end
    end.

%% @doc 命格升星
-spec natal_star_up(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
natal_star_up(_Role, _ItemId, 0) ->
    {false, ?T("参数错误")};
%%    Cache = #{item_id => ItemId, set_id => 0},
%%    case check_lev_up([item, expend], Role, Cache) of
%%        {Item = #item{base_id = BId, enchant = Lev}, Expend, Attr, _Star} ->
%%            GL = format:val_to_loss(Expend, natal_star_up),
%%            case role_gain:do(Role, GL) of
%%                {ok, NRole} ->
%%                    log:log_gain(GL, Role, NRole, ?log_star, util:fbin("命格升星:bid:~w,当前星数:~w", [BId, Lev])),
%%                    NewItem0 = Item#item{enchant = Lev + 1, attr = Attr},
%%                    NewItem = get_natal_attr_power(NewItem0),
%%                    NewItems = lists:keystore(ItemId, #item.id, Items, NewItem),
%%                    NRole1 = NRole#role{p_bag = PB#package{items = NewItems}},
%%                    NewRole = role_trigger:fire(#evt_star_natal_level_up{natal = NewItem}, NRole1),
%%                    package:push_gain([{?package_type_bag, [], [], [NewItem]}], Role),
%%                    rank_listener:handle(days_star, NewRole, 1),
%%                    {ok, NewRole};
%%                {false, #loss{msg = Msg}} ->
%%                    {false, Msg}
%%            end;
%%        {false, Msg} ->
%%            {false, Msg}
%%    end;
natal_star_up(Role = #role{}, ItemId, SetId) ->
    Cache = #{item_id => ItemId, set_id => SetId},
    case check_star_up([item, star_expend], Role, Cache) of
        {Item = #item{base_id = BId, star_lev = Lev}, Expend, Attr, Star = #star{natals = Natals}} ->
            GL = format:val_to_loss(Expend, natal_star_up),
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_star, util:fbin("命格升星:bid:~w,当前星数:~w 套装id:~w", [BId, Lev, SetId])),
                    NewItem = Item#item{star_lev = Lev + 1, attr = Attr},
                    NewNatals = lists:keystore(ItemId, #item.id, Natals, NewItem),
                    NRole2 = star_lib:cal_star(NRole, Star#star{natals = NewNatals}),
                    NRole3 = partner_lib:ref_partner_by_type(NRole2, [], get_fetter(Role, SetId)),
                    NewRole = role_trigger:fire(#evt_star_natal_level_up{natal = NewItem}, NRole3),
                    rank_listener:handle(days_star, NewRole, 1),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

check_can_ev_up(#item{enchant = Enchant, base_id = Bid, break_count = Breaklev}) ->
    case star_data:get_natal_lev_max_lev({Bid, Breaklev}) of
        MaxLev when is_integer(MaxLev) andalso Enchant < MaxLev->
            true;
        _ ->
            false
    end.
do_auto_lev_up(_MyNum, [], _SetId, _DoNum, _L, _Enchant, []) ->
    {false, ?T("命格已满级，前往突破提升等级上限")};
do_auto_lev_up(_MyNum, [], _SetId, DoNum, L, Enchant, _DoList) ->
    {DoNum, L, Enchant};
do_auto_lev_up(MyNum, [Natals = #item{enchant = Enchant, type = Type} | DoNatals], SetId, DoNum, L, Enchant2, DoList) ->
    case check_can_ev_up(Natals) of
        true ->
            case star_data:get_natal_lev_up_expend({SetId, Type, Enchant}) of
                [{_, Expend}|_] when MyNum>= Expend ->
                    do_auto_lev_up(MyNum - Expend, DoNatals, SetId, DoNum + Expend, [Natals#item{enchant = Enchant+1} | L], min(Enchant+1, Enchant2), [Type | DoList]);
                _ ->
                    do_auto_lev_up(MyNum, DoNatals, SetId, DoNum, [Natals | L], Enchant2, [Type | DoList])
            end;
        _ ->
            do_auto_lev_up(MyNum, DoNatals, SetId, DoNum, [Natals | L], Enchant2, DoList)
    end.
%% @doc 命格升级
-spec natal_lev_up(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}, pos_integer()} | {false, binary()}.
natal_lev_up(Role = #role{p_bag = PBag}, SetId, 0) ->
    case star:get_star(Role, SetId) of
        Star = #star{natals = Natals} ->
            case  package:count(by_base_id, 10301, PBag) of
                {_, MyNum} ->
                    case do_auto_lev_up(MyNum, Natals, SetId, 0, [], 999, []) of
                        {Expend, NewNatals, Enchant2} when Expend > 0 ->
                            GL = format:val_to_loss([{10301, Expend}], natal_lev_up),
                            case role_gain:do(Role, GL) of
                                {ok, NRole} ->
                                    log:log_gain(GL, Role, NRole, ?log_star, util:fbin("命格一键升级:套装id:~w", [SetId])),
                                    NRole2 = star_lib:cal_star(NRole, Star#star{natals = NewNatals}),
                                    NRole3 = partner_lib:ref_partner_by_type(NRole2, [], get_fetter(Role, SetId)),
                                    NewRole = role_trigger:fire(#evt_star_natal_level_up{}, NRole3),
                                    rank_listener:handle(days_star, NewRole, 1),
                                    {ok, NewRole, Enchant2};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("材料不足")}
                    end;
                _ ->
                    {false, ?T("材料不足")}
            end;
        false ->
            {false, ?T("参数错误, 该星命未激活")}
    end;
natal_lev_up(Role = #role{}, SetId, ItemId) ->
    Cache = #{item_id => ItemId, set_id => SetId},
    case check_star_up([lev_item, lev_limit, lev_expend], Role, Cache) of
        {Item = #item{base_id = BId, enchant = Lev}, Expend, Attr, Star = #star{natals = Natals}} ->
            GL = format:val_to_loss(Expend, natal_lev_up),
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_star, util:fbin("命格升级:bid:~w,当前星数:~w 套装id:~w", [BId, Lev, SetId])),
                    NewItem = Item#item{enchant = Lev + 1, attr = Attr},
                    NewNatals = lists:keystore(ItemId, #item.id, Natals, NewItem),
                    NRole2 = star_lib:cal_star(NRole, Star#star{natals = NewNatals}),
                    NRole3 = partner_lib:ref_partner_by_type(NRole2, [], get_fetter(Role, SetId)),
                    NewRole = role_trigger:fire(#evt_star_natal_level_up{natal = NewItem}, NRole3),
                    rank_listener:handle(days_star, NewRole, 1),
                    {ok, NewRole, Lev + 1};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 命格突破
-spec natal_break_up(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
natal_break_up(Role = #role{}, SetId, ItemId) ->
    Cache = #{item_id => ItemId, set_id => SetId},
    case check_star_up([lev_item, break_limit, break_expend], Role, Cache) of
        {Item = #item{base_id = BId, break_count = Lev}, Expend, Attr, Star = #star{natals = Natals}} ->
            GL = format:val_to_loss(Expend, natal_lev_up),
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?log_star, util:fbin("命格突破:bid:~w,当前星数:~w 套装id:~w", [BId, Lev, SetId])),
                    NewItem = Item#item{break_count = Lev + 1, attr = Attr},
                    NewNatals = lists:keystore(ItemId, #item.id, Natals, NewItem),
                    NRole2 = star_lib:cal_star(NRole, Star#star{natals = NewNatals}),
                    NRole3 = partner_lib:ref_partner_by_type(NRole2, [], get_fetter(Role, SetId)),
                    NewRole = role_trigger:fire(#evt_star_natal_level_up{natal = NewItem}, NRole3),
                    rank_listener:handle(days_star, NewRole, 1),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.

%% 命格升级判断
%%check_star_up([item|Other], Role, Cache = #{item_id := ItemId, set_id := SetId}) when SetId == 0 ->
%%    case package:fetch(?package_type_bag, ItemId, Role) of
%%        {ok, Item = #item{quality = Quality}} when Quality>= ?quality_orange ->
%%            check_star_up(Other, Role, Cache#{item => Item, star => #star{}});
%%        {ok, _Item} ->
%%            {false, ?T("命格品质不足, 不能升星")};
%%        _ ->
%%            {false, ?T("找不到该命格")}
%%    end;
check_star_up([item|Other], Role, Cache = #{item_id := ItemId, set_id := SetId}) ->
    case star:get_star(Role, SetId) of
        false -> {false, ?T("参数错误, 该星命未激活")};
        Star = #star{natals = Natals} ->
            case lists:keyfind(ItemId, #item.id, Natals) of
                false ->
                    {false, ?T("参数错误, 该星命找不到该命格")};
                Item = #item{quality = Quality} when Quality>= ?quality_orange ->
                    check_star_up(Other, Role, Cache#{item => Item, star => Star});
                _ ->
                    {false, ?T("命格品质不足, 不能升星")}
            end
    end;
check_star_up([lev_item|Other], Role, Cache = #{item_id := ItemId, set_id := SetId}) ->
    case star:get_star(Role, SetId) of
        Star = #star{natals = Natals} ->
            case lists:keyfind(ItemId, #item.id, Natals) of
                Item = #item{} ->
                    check_star_up(Other, Role, Cache#{item => Item, star => Star});
                false ->
                    {false, ?T("参数错误, 该星命找不到该命格")}
            end;
        false ->
            {false, ?T("参数错误, 该星命未激活")}
    end;
check_star_up([lev_limit|Other], Role, Cache = #{item := Item}) ->
    #item{enchant = Enchant, base_id = Bid, break_count = Breaklev} = Item,
    case star_data:get_natal_lev_max_lev({Bid, Breaklev}) of
        MaxLev when is_integer(MaxLev) andalso Enchant < MaxLev->
            check_star_up(Other, Role, Cache);
        _ ->
            {false, ?T("该命格已满级")}
    end;
check_star_up([break_limit|Other], Role, Cache = #{item := Item}) ->
    #item{enchant = Enchant, base_id = Bid, break_count = Breaklev} = Item,
    case star_data:get_natal_lev_max_lev({Bid, Breaklev}) of
        MaxLev when is_integer(MaxLev) andalso Enchant >= MaxLev->
            check_star_up(Other, Role, Cache);
        _ ->
            {false, ?T("命格满级才能继续突破")}
    end;
check_star_up([star_expend|_], _Role, #{item := Item, star := Star}) ->
    #item{star_lev = Enchant, base_id = BId} = Item,
    case star_data:get_natal_star_up_expend({BId, Enchant}) of
        undefined ->
            {false, ?T("该命格已满级")};
        Expend ->
            Attr = star_data:get_natal_star_up_attr({BId, Enchant + 1}),
            {Item, Expend, Attr, Star}
    end;
check_star_up([lev_expend|_], _Role, #{item := Item, star := Star, set_id := SetId}) ->
    #item{enchant = Enchant, type = Type} = Item,
    case star_data:get_natal_lev_up_expend({SetId, Type, Enchant}) of
        undefined ->
            {false, ?T("该命格已满级")};
        Expend ->
            Attr = star_data:get_natal_lev_up_attr({SetId, Type, Enchant + 1}),
            {Item, Expend, Attr, Star}
    end;
check_star_up([break_expend|_], _Role, #{item := Item, star := Star}) ->
    #item{break_count = Enchant, base_id = BId} = Item,
    case star_data:get_natal_break_up_expend({BId, Enchant}) of
        undefined ->
            {false, ?T("该命格已满突破")};
        [] ->
            {false, ?T("该命格已达突破上限 不能继续突破")};
        Expend ->
            Attr = star_data:get_natal_break_up_attr({BId, Enchant + 1}),
            {Item, Expend, Attr, Star}
    end.

%% @doc 获取星命羁绊英雄id
-spec get_fetter(#role{}, pos_integer()) -> list().
get_fetter(#role{m_star = #m_star{fetter_list = List}}, SetId) ->
    [Id||{SetIdT, _, Id} <- List, SetIdT == SetId].

%% 卸下命格参数判断
check_drop_natal(Role, SetId, ItemId) ->
    case star:get_star(Role, SetId) of
        false -> {false, ?T("该星命未开启")};
        Star = #star{natals = Natals} ->
            case lists:keytake(ItemId, #item.id, Natals) of
                false -> {false, ?T("找不到该命格")};
                {value, I, Other} ->
                    {ok, I, Star#star{natals = Other}}
            end
    end.

%% 穿戴参数判断
can_dress(Role, SetId, NatalId) ->
    case star:get_star(Role, SetId) of
        false ->
            {false, ?T("该星命未开启")};
        Star ->
            case package:fetch(?package_type_bag, NatalId, Role) of
                {ok, I} ->
                    case star_lib:is_natal(I) of
                        true -> {ok, I, Star};
                        _ -> {false, ?T("非命格无法穿戴")}
                    end;
                _ ->
                    {false, ?T("找不到该命格")}
            end
    end.
