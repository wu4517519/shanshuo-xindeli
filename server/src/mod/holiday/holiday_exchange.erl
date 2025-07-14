%%----------------------------------------------------
%% 活动商城
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_exchange).
-export([
    get_info/1
    ,buy/4
    ,buy2/3
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").

%% 常量 所有带商城处理的活动id
-define(holiday_exchange_all,
    [?hd_3003_func_drop, ?hd_93003_func_drop, ?hd_993003_func_drop
    ,?hd_3010_func_drop, ?hd_93010_func_drop, ?hd_993010_func_drop
    ,?hd_3011_func_drop, ?hd_93011_func_drop, ?hd_993011_func_drop
    ,?hd_3012_func_drop, ?hd_93012_func_drop, ?hd_993012_func_drop
    ,?hd_3017_func_drop, ?hd_93017_func_drop, ?hd_993017_func_drop
    ,?hd_3018_func_lantern_adventure, ?hd_93018_func_lantern_adventure, ?hd_993018_func_lantern_adventure
    ,?hd_3031_func_lantern_adventure, ?hd_93031_func_lantern_adventure, ?hd_993031_func_lantern_adventure
    ,?hd_3032_func_lantern_adventure, ?hd_93032_func_lantern_adventure, ?hd_993032_func_lantern_adventure
    ,?hd_3033_func_lantern_adventure, ?hd_93033_func_lantern_adventure, ?hd_993033_func_lantern_adventure, ?hd_9993033_func_lantern_adventure
    ,?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch
    ,?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard
    ,?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly
    ,?hd_3049_func_valentines, ?hd_93049_func_valentines, ?hd_993049_func_valentines
    ]).

%% @doc 获取商城信息
-spec get_info(#role{}) -> [].
get_info(Role) ->
    get_exchange(?holiday_exchange_all, Role, []).
get_exchange([], _Role, L) -> L;
get_exchange([Bid|Other], Role, L) ->
    case holiday_lib:get_mod(Bid) of
        undefined ->
            get_exchange(Other, Role, L);
        holiday_rule_desc ->
            get_exchange(Other, Role, L);
        Mod ->
            case holiday_lib:get_open_holiday(Role, Bid) of
                Holiday = #holiday{} ->
                    ExchangeL = Mod:get_exchange_info(Holiday, Role),
                    get_exchange(Other, Role, ExchangeL ++ L);
                _ ->
                    get_exchange(Other, Role, L)
            end
    end.

%% @doc 商城购买
-spec buy(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, pos_integer(), #role{}} | {false, binary()}.
buy(Role, Bid, Aim, Num) ->
    case holiday_lib:get_mod(Bid) of
        undefined ->
            {false, ?T("没有该活动商城数据")};
        holiday_rule_desc ->
            {false, ?T("该活动没有商城数据")};
        Mod ->
            case holiday_lib:get_open_holiday(Role, Bid) of
                Holiday = #holiday{} ->
                    case Mod:take(Holiday, Role, Aim, Num) of
                        {error, Msg} ->
                            {false, Msg};
                        {ok, _, NewRole} ->
                            BuyNum = exchange:get_holiday_buy_num(Aim, NewRole, Holiday),
                            {ok, BuyNum, NewRole}
                    end;
                _ ->
                    {false, ?T("活动已结束")}
            end
    end.

%% @doc 满减商城购买
-spec buy2(#role{}, pos_integer(), list()) -> {ok, pos_integer(), #role{}} | {false, binary()}.
buy2(Role, Bid, IdsT) ->
    case holiday_lib:get_open_holiday(Role, Bid) of
        Holiday = #holiday{camp_id = CampId, reward = Reward} ->
            Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
            Ids = item_lib:merge(IdsT, []),
            case chenk_can_buy(Ids, Reward, Lists, 0, []) of
                {false, Msg} ->
                    {false, Msg};
                {ok, ExpendGold, Award, NewList} ->
                    Gain = format:val_to_gain(Award, holiday_3021_func),
                    Loss = format:val_to_loss([{?assets_gold, ExpendGold}], holiday_3021_func),
                    case role_gain:do_notice(Role, Gain ++ Loss) of
                        {ok, NRole} ->
                            log:log_gain(Gain ++ Loss, Role, NRole, ?LS("运营活动_满减商城"), util:fbin("满减商城购买:~w", [{IdsT, Ids}])),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                            holiday:push_bid_can_reward(NewRole, Bid),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, <<>>, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end
            end;
        _ ->
            {false, ?T("活动已结束")}
    end.
chenk_can_buy([], _Reward, Lists, AllPrice, Awards) ->
    DelPrice = holiday_full_exchange_data:get(AllPrice),
    {ok, AllPrice - DelPrice, Awards, Lists};
chenk_can_buy([{Id, Num} | Ids], Reward, Lists, AllPrice, Awards) ->
    MyNum = list_util:keyfind(Id, Lists, 0),
    case lists:keyfind(Id, 1, Reward) of
        {_, _Name, ItemId, ItemNum, Price, LimitCount, _LimitType} when LimitCount >= (Num + MyNum) ->
            chenk_can_buy(Ids, Reward, lists:keystore(Id, 1, Lists, {Id, Num + MyNum}), Price * Num + AllPrice, [{ItemId, ItemNum * Num} | Awards]);
        _ ->
            {false, util:fbin(?T("不存在的商品~w"), Id)}
    end.