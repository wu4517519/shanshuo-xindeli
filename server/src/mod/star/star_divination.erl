%%----------------------------------------------------
%% "星命占卜"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_divination).
-export([
    init/0
    ,get_info/1
    ,divination/3
    ,ref/1
    ,five_flush/1
]).
-include("common.hrl").
-include("role.hrl").
-include("star.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").

%% @doc 初始化
-spec init() -> #m_star_divination{}.
init() -> #m_star_divination{}.

%% @doc 5点更新
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role = #role{m_star_divination = MDivination = #m_star_divination{luck = Luck}}) ->
    NewLuck = do_ref(Role, Luck),
    NewMDivination = MDivination#m_star_divination{
        ref_count = 0
        ,luck = NewLuck
        ,flag = 0,
        day_gold_count = 0,
        day_hun_count = 0
    },
    {ok, Role#role{m_star_divination = NewMDivination}}.


%% 请求占卜信息
-spec get_info(#role{}) -> term().
get_info(#role{m_star_divination = #m_star_divination{luck = Luck, quality = Quality,
    flag = Flag, ref_count = RefCount, day_gold_count = DayCount, all_count = AllCount}}) ->
    EndCount = get_end_count(AllCount),
    {Quality, Luck, EndCount, RefCount, DayCount, Flag}.
get_end_count(AllCount) ->
    [MastCount|_] = star_divination_data:get_mast_list(),
    MastCount - (AllCount rem MastCount).

%% @doc 运势刷新
-spec ref(#role{}) -> {false, binary()} | {ok, #role{}, pos_integer(), pos_integer()}.
ref(Role = #role{m_star_divination = MDivination =  #m_star_divination{ref_count = RefCount, luck = Luck}}) ->
    Expend = star_divination_data:get_expend(RefCount + 1),
    Loss = format:val_to_loss(Expend, star_divination_ref),
    case role_gain:do(Role, Loss) of
        {ok, NRole} ->
            log:log_gain(Loss, Role, NRole, ?log_star_divination, util:fbin("运势刷新次数:~w",[RefCount + 1])),
            NewLuck = do_ref(NRole, Luck),
            NewMDivination = MDivination#m_star_divination{luck = NewLuck, ref_count = RefCount + 1},
            NewRole = NRole#role{m_star_divination = NewMDivination},
            {ok, NewRole, NewLuck, RefCount + 1};
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        _ ->
            {false, ?T("资产不足")}
    end.
do_ref(Role, OldLuck) ->
    OnwerStar =
    case get_star_list(Role) of
        List when length(List) >1 ->
            lists:delete(OldLuck, List);
        L -> L
    end,
    RnadList0 = star_divination_data:get_luck_rands(),
    RnadList = [{SetId, Pro}|| {SetId, Pro} <- RnadList0, lists:member(SetId, OnwerStar)],
    NewLuck =
    case util:rand_list(RnadList, 2) of
        {NewLuckT, _} -> NewLuckT;
        _ -> OldLuck
    end,
    NewLuck.

%% @doc 占卜
-spec divination(#role{}, pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
divination(Role = #role{m_star_divination = #m_star_divination{flag = Flag}}, Type = ?star_divination_type_1, Count) ->
    case check_can_divination([count, expend], Role, Type, Count) of
        {ok, Role2 = #role{m_star_divination = MStarDivination = #m_star_divination{flag = NewFlag}}, Loss} ->
            OnwerStar = get_star_list(Role2),
            {NewMStarDivination = #m_star_divination{quality = Quality, day_gold_count = DayCount, luck = Luck, all_count = AllCount}, ItemListT} = do_divination(MStarDivination, Count, Type, [], OnwerStar),
            ItemList = [{Id,Num}||{Id, Num, _, _}<-ItemListT],
            OtehrItem = get_other_award(Type, Count),
            Award = ItemList ++ OtehrItem,
            GL = format:val_to_gain(Award, star_divination),
            case role_gain:do(Role2, GL) of
                {ok, NRole} ->
                    log:log_gain(GL++Loss, Role, NRole, ?log_star_divination, util:fbin("占卜类型:~w,次数:~w,当前品质:~w,运势:~w,奖励:~w, flag:~w",[Type, Count, Quality, Luck, Award, Flag])),
                    NRole1 = NRole#role{m_star_divination = NewMStarDivination},
                    NewRole0 = role_trigger:fire(#evt_star_divination{type = Type, count = Count}, NRole1),
                    NewRole = days_rank_mgr:in_rank(divination, NewRole0, Count),
                    EndCount = get_end_count(AllCount),
                    do_notice(NewRole, ItemListT),
                    LogMsg = get_log_msg(Type, Count),
                    log:save(join, {NewRole, ?LS("产出类玩法"), LogMsg}),
                    {ok, NewRole, EndCount, Quality, DayCount, NewFlag, ItemList, OtehrItem};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("占卜失败")}
            end;
        {false, Msg} ->
            {false, Msg};
        _ ->
            {false, ?T("资产不足")}
    end;
divination(_Role, _, _Count) ->
    {false, ?T("参数错误, 没有该类型的占卜")}.

do_notice(Role, ItemList) ->
    List1 = [{Id,Num}||{Id, Num, Q, _}<-ItemList, Q == 4],
    List2 = [{Id,Num}||{Id, Num, Q, _}<-ItemList, Q == 5],
    case List1 =/=[] of
        true ->
            Msg1 = color:msg(?T("星夜如斯，冒险者~ts在~ts时抓住了一丝灵感，意外获得了橙色命格：~ts, ~ts"), [{role, Role#role.name}, {string, {star1, ?T("观星")}}, {item, List1}, {href, {?click_type_star_divination, green, [], ?T("【我要观星】")}}]),
            notice:broadcast(rumor, Msg1);
        _ ->
            ok
    end,
    case List2 =/=[] of
        true ->
            Msg2 = color:msg(?T("星河漫漫，冒险者~ts在~ts时灵光一闪，领悟了星命的终极奥秘，获得红色命格：~ts，~ts"), [{role, Role#role.name}, {string, {star1, ?T("观星")}}, {item, List2}, {href, {?click_type_star_divination, green, [], ?T("【我要观星】")}}]),
            notice:broadcast(rumor, Msg2);
        _ ->
            ok
    end.

check_can_divination([count|Other], Role = #role{m_star_divination = MStarDivination}, ?star_divination_type_1, Count) ->
    LimitCount = star_divination_data:get_constant(divine_times),
    DayCount = MStarDivination#m_star_divination.day_gold_count,
    case DayCount + Count > LimitCount of
        true -> {false, ?T("超出每日钻石召唤限制")};
        _ ->
            check_can_divination(Other, Role, ?star_divination_type_1, Count)
    end;
check_can_divination([count|Other], Role, Type, Count) ->
    check_can_divination(Other, Role, Type, Count);
check_can_divination([expend|_], Role = #role{m_star_divination = M = #m_star_divination{flag = 0}} , ?star_divination_type_1, 1) ->
    {ok, Role#role{m_star_divination = M#m_star_divination{flag = 1}}, []};
check_can_divination([expend|_], Role, Type, Count) ->
    case get_expend(Type, Count) of
        {false, Msg} -> {false, Msg};
        Expend ->
            Loss = format:val_to_loss(Expend, star_divination),
            case role_gain:do(Role, Loss) of
                {ok, Role2} ->
                    {ok, Role2, Loss};
                {false, #loss{msg = Msg}} ->
                    case Type == ?star_divination_type_2 of
                        true -> {false, ?T("星魂不足")};
                        _ ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("资产不足")}
            end
    end.

do_divination(MStarDivination, Count, _Type, Items, _OnwerStar) when Count =< 0 ->
    {MStarDivination, Items};
do_divination(MStarDivination = #m_star_divination{luck = Luck, quality = Quality, all_count = AllCount}, Count, Type, Items, OnwerStar) ->
    Item = do_divination_once(Luck, Quality, OnwerStar),
    NewCount = AllCount + 1,
    NextQuality = get_next_quality(Quality, NewCount, Type),
    NewMStarDivination0 = MStarDivination#m_star_divination{quality = NextQuality, all_count = NewCount},
    NewMStarDivination = add_type_count(NewMStarDivination0, Type),
    do_divination(NewMStarDivination, Count-1, Type, [Item|Items], OnwerStar).


add_type_count(MStarDivination = #m_star_divination{day_gold_count = DayCount}, ?star_divination_type_1) ->
    MStarDivination#m_star_divination{day_gold_count = DayCount + 1};
add_type_count(MStarDivination = #m_star_divination{day_hun_count = DayCount}, ?star_divination_type_2) ->
    MStarDivination#m_star_divination{day_hun_count = DayCount + 1};
add_type_count(MStarDivination, _Type) ->
    MStarDivination.


get_next_quality(Quality, Count, Type) ->
    [MastCount|_] = star_divination_data:get_mast_list(),
    EndCount = MastCount - (Count rem MastCount),
    RandList =
    case EndCount == 1 of
        true ->
            L = star_divination_data:get_mast(MastCount),
            list_util:keyfind(Type, L, []);
        _ -> star_divination_data:get_next_type_rands({Type, Quality})
    end,
    {NewQuality, _} = util:rand_list(RandList, 2),
    NewQuality.

do_divination_once(Luck, Quality, OnwerStar) ->
    LuckPro = star_divination_data:get_luck_pro(Luck),
    AllRandList0 = star_divination_data:get_divination_ran1(Quality),
    AllRandList = [{SetId, AwardId0, Pro}|| {SetId, AwardId0, Pro} <- AllRandList0, lists:member(SetId, OnwerStar)],
    {_, AwardId, _} =
    case util:rand_per_mille(LuckPro) of
        true ->
            lists:keyfind(Luck, 1, AllRandList);
        _ ->
            util:rand_list(AllRandList, 3)
    end,
    RandList = star_divination_data:get_divination_ran2(AwardId),
    {Id, Num, Q, Name, _} = util:rand_list(RandList, 5),
    {Id, Num, Q, Name}.


get_expend(?star_divination_type_1, 1) -> [star_divination_data:get_constant(divine_change)];
get_expend(?star_divination_type_1, 10) -> [star_divination_data:get_constant(divine_change10)];
get_expend(?star_divination_type_2, 1) -> [star_divination_data:get_constant(divine_cost)];
get_expend(?star_divination_type_2, 10) -> [star_divination_data:get_constant(divine_cost10)];
get_expend(_, _) -> {false, ?T("找不到该占卜类型")}.

get_other_award(?star_divination_type_1, 1) -> [star_divination_data:get_constant(divine_buy)];
get_other_award(?star_divination_type_1, 10) -> [star_divination_data:get_constant(divine_buy10)];
get_other_award(_Type, _Count) -> [].

get_log_msg(?star_divination_type_1, 1) -> ?LS("钻石占卜1次");
get_log_msg(?star_divination_type_1, 10) -> ?LS("钻石占卜10次");
get_log_msg(?star_divination_type_2, 1) -> ?LS("星魂占卜1次");
get_log_msg(_, _) -> ?LS("星魂占卜10次").

%% 获取已激活的星命
get_star_list(#role{m_star = #m_star{star_list = []}}) ->
    [1];
get_star_list(#role{m_star = #m_star{star_list = List}}) ->
    [Id|| #star{set_id = Id} <- List].
