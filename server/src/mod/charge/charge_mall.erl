%%----------------------------------------------------
%% 礼包商城
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(charge_mall).
-export([
    charge_mall_id_list/1
    ,push_point/1
    ,login/1
    ,apply_timer/1
    ,ready/1
    ,ref_point/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_fire_gift.hrl").
-include("exchange.hrl").
-include("charge.hrl").
-include("timer.hrl").

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Timer1 = #timer{id = charge_mall_point, timeout = 300 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
    NewRole = role_timer:set(Timer1, Role),     %%在线时定时检查红点
    {ok, NewRole}.

apply_timer(Role) ->
    NRole = ref_point(Role),
    Timer1 = #timer{id = charge_mall_point, timeout = 300 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
    NewRole = role_timer:set(Timer1, NRole),
    {ok, NewRole}.

%% @doc 商业区红点登录时主动推送
-spec ready(#role{}) -> {ok, #role{}}.
ready(Role) ->
    NRole = ref_point(Role),
    {ok, NRole}.

%% 刷新、推送红点
ref_point(Role) ->
    {NRole, _} = holiday_fire_gift:get_info(Role),
    push_point(NRole),
    NRole.

%% @doc 获取符合开启条件的商城id
-spec charge_mall_id_list(#role{}) -> ok.
charge_mall_id_list(Role) ->
    MallList = charge_mall_data:get_mall_list(),
    Fun = fun({Id, Cond}, Acc) ->
        Cond2 = charge_mall_data:get_mall_cond2(Id),
        case Cond2 of
            [_ | _] ->
                case check_cond2(Role, Cond2) of
                    true -> %% 条件2满足则直接开启
                        [Id | Acc];
                    _ ->    %% 条件2不满足则判断条件1
                        case check_cond(Role, Cond) of
                            true ->
                                case Id =:= 9 of
                                    true ->     %% 触发礼包商城，有触发礼包才展示图标
                                        Now = date:unixtime(),
                                        {NewGiftList, _} = holiday_fire_gift:ref_gift_list(Role),
                                        NewGiftList1 = [F || F = #fire_gift_info{end_time = EndTime} <- NewGiftList, Now =< EndTime],
                                        case NewGiftList1 of
                                            [_ | _] ->
                                                [Id | Acc];
                                            _ ->
                                                Acc
                                        end;
                                    _ ->
                                        [Id | Acc]
                                end;
                            _ ->
                                Acc
                        end
                end;
            _ ->    %% 条件2为空则判断条件1
                case check_cond(Role, Cond) of
                    true ->
                        case Id =:= 9 of
                            true ->     %% 触发礼包商城，有触发礼包才展示图标
                                Now = date:unixtime(),
                                {NewGiftList, _} = holiday_fire_gift:ref_gift_list(Role),
                                NewGiftList1 = [F || F = #fire_gift_info{end_time = EndTime} <- NewGiftList, Now =< EndTime],
                                case NewGiftList1 of
                                    [_ | _] ->
                                        [Id | Acc];
                                    _ ->
                                        Acc
                                end;
                            _ ->
                                [Id | Acc]
                        end;
                    _ ->
                        Acc
                end
        end
    end,
    List = lists:foldl(Fun, [], MallList),
    Fun1 = fun(Id, Acc) ->
        SonList = charge_mall_data:get_son_mall(Id),
        case SonList of
            [_ | _] ->
                Fun2 = fun(Id1) ->
                    not lists:member(Id1, List)
                end,
                case lists:all(Fun2, SonList) of
                    true ->
                        Acc;
                    _ ->
                        [Id | Acc]
                end;
            _ ->
                [Id | Acc]
        end
    end,
    List1 = lists:foldl(Fun1, [], List),
    List1.

check_cond2(_Role, []) ->
    true;
check_cond2(Role, [H | T]) ->
    case do_check_cond(Role, H) of
        true ->
            check_cond(Role, T);
        _ ->
            false
    end.

check_cond(_Role, []) ->
    true;
check_cond(Role, [H | T]) ->
    case do_check_cond(Role, H) of
        true ->
            check_cond(Role, T);
        _ ->
            false
    end.

do_check_cond(#role{lev = Lev}, {lev, Val}) ->
    case Lev >= Val of
        true ->
            true;
        _ ->
            false
    end;
do_check_cond(Role = #role{}, {charge_num, Val}) ->
    AllCharge = charge_misc:charge_sum(Role),
    case AllCharge >= Val of
        true ->
            true;
        _ ->
            false
    end;
do_check_cond(_Role = #role{}, {open_day, Val}) ->
    Day = date:open_srv_day(),
    case Day >= Val of
        true ->
            true;
        _ ->
            false
    end;
do_check_cond(_Role, _) ->
    true.

%% @doc 商业区红点
-spec push_point(#role{}) -> ok.
push_point(Role = #role{m_holiday_fire_gift = #m_holiday_fire_gift{gift_list = GiftList}, m_charge = #m_charge{week_gift = WeekGift, month_gift = MonthGift}}) ->
    Now = date:unixtime(),
    MallList = charge_mall_id_list(Role),   %% 已开启的商店列表
    %% 周月免费礼包红点
    LoopList = [PackageId || {PackageId, Price} <- misc_data:gift_info(), Price =:= 0],
    Fun = fun(PackageId, {Acc1, Acc2}) ->
        {GiftType, LimitCount} = misc_data:loop_gift(PackageId),
        case GiftType of
            ?charge_gift_type_week ->
                {_, BuyCount} = list_util:keyfind(PackageId, 1, WeekGift, {PackageId, 0}),
                util:if_true(BuyCount < LimitCount andalso lists:member(6, MallList), {max(1, Acc1), Acc2}, {max(0, Acc1), Acc2});
            _ ->
                {_, BuyCount} = list_util:keyfind(PackageId, 1, MonthGift, {PackageId, 0}),
                util:if_true(BuyCount < LimitCount andalso lists:member(7, MallList), {Acc1, max(2, Acc2)}, {Acc1, max(0, Acc2)})
        end
    end,
    {Flag1, Flag2} = lists:foldl(Fun, {0, 0}, LoopList),
    %% 触发免费礼包红点
    NewGiftList1 = [F || F = #fire_gift_info{charge_id = ChargeId, buy_count = BuyCount, limit_count = LimitCount, end_time = EndTime} <- GiftList, Now =< EndTime andalso BuyCount < LimitCount andalso holiday_fire_gift_data:get_price(ChargeId) =:= 0],
    Flag3 = util:if_true(length(NewGiftList1) > 0, 3, 0),
    %% 精灵商店满免费刷新次数红点
    MaxFreeCount = exchange_data:get_const(max_free_times),
    FreeRefCount = exchange:get_mystery_free(Role, ?exchange_mystery),
    Flag4 = util:if_true(FreeRefCount >= MaxFreeCount, 4, 0),
    List = [Flag || Flag <- [Flag1, Flag2, Flag3, Flag4], Flag =/= 0],
    sys_conn:pack_send(21024, {List}),
    ok.