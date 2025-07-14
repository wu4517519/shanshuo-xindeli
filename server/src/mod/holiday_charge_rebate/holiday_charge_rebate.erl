%%----------------------------------------------------
%%  元旦充值返利
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_charge_rebate).
-export([
    init/0
    ,zero_flush/1
    ,push_base_info/1
    ,push_point/1
    ,click_ico/1
    ,click_log/1
    ,fire/2
]).
-include("common.hrl").
-include("role.hrl").
-include("log.hrl").
-include("holiday_charge_rebate.hrl").
-include("holiday.hrl").
-include("var.hrl").
-include("game_assets.hrl").

%% @doc 初始化
-spec init() -> #m_holiday_charge_rebate{}.
init() -> #m_holiday_charge_rebate{}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_charge_rebate = MH = #m_holiday_charge_rebate{rebate_gold = RebateGold, is_start = IsStart, camp_id = CampId}}) ->
    NewRole =
    case holiday_lib:get_open_holiday(Role, [?hd_1047_charge_rebate, ?hd_91047_charge_rebate, ?hd_991047_charge_rebate]) of
        #holiday{camp_id = CampId} ->
            Role;
        #holiday{camp_id = NewCampId} ->
            case IsStart of   %% 上报所有开启了该活动的玩家在活动结束时的剩余返利钻石数量
                ?true ->
%%                    Residue = holiday_charge_rebate_data:get_const(rebate_gold_sum),
%%                    Num = Residue - RebateGold,
%%                    log:save(charge_rebate_residue, {Role, util:fbin(?LS("剩余返利钻石数量：~w"), [Num])}),
                    ok;
                _ ->
                    skip
            end,
            NRole1 = Role#role{m_holiday_charge_rebate = MH#m_holiday_charge_rebate{rebate_gold = 0, first_click = ?false, first_point = ?false, is_start = ?true, ext = [], camp_id = NewCampId}},
            push_point(NRole1),
            NRole1;
        _ ->
            case IsStart of   %% 上报所有开启了该活动的玩家在活动结束时的剩余返利钻石数量
                ?true ->
%%                    Residue = holiday_charge_rebate_data:get_const(rebate_gold_sum),
%%                    Num = Residue - RebateGold,
%%                    log:save(charge_rebate_residue, {Role, util:fbin(?LS("剩余返利钻石数量：~w"), [Num])}),
                    ok;
                _ ->
                    skip
            end,
            NRole1 = Role#role{m_holiday_charge_rebate = MH#m_holiday_charge_rebate{rebate_gold = 0, first_click = ?false, first_point = ?false, is_start = ?false, ext = [], camp_id = 0}},
            NRole1
    end,
    {ok, NewRole}.

%% @doc 请求红点
-spec push_point(#role{}) -> ok.
push_point(Role = #role{m_holiday_charge_rebate = #m_holiday_charge_rebate{first_point = FirstPoint}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_1047_charge_rebate, ?hd_91047_charge_rebate, ?hd_991047_charge_rebate]) of
        #holiday{} ->
            case FirstPoint of   %% 活动期间首次登录有红点
                ?false ->
                    sys_conn:pack_send(28102, {?true, <<>>});
                _ ->
                    sys_conn:pack_send(28102, {?false, <<>>})
            end;
        _ ->
            sys_conn:pack_send(28102, {?false, ?T("活动未开启")})
    end.

%% @doc 点击图标
-spec click_ico(#role{}) -> ok.
click_ico(Role = #role{m_holiday_charge_rebate = MH = #m_holiday_charge_rebate{first_point = FirstPoint}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_1047_charge_rebate, ?hd_91047_charge_rebate, ?hd_991047_charge_rebate]) of
        #holiday{} ->
            case FirstPoint of   %% 活动期间首次登录有红点
                ?false ->
                    NRole1 = Role#role{m_holiday_charge_rebate = MH#m_holiday_charge_rebate{first_point = ?true}},
                    push_point(NRole1),
                    {ok, NRole1};
                _ ->
                    {false, ?T("红点已消失")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 充值返利信息
-spec push_base_info(#role{}) -> ok.
push_base_info(Role = #role{m_holiday_charge_rebate = #m_holiday_charge_rebate{rebate_gold = RebateGold}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_1047_charge_rebate, ?hd_91047_charge_rebate, ?hd_991047_charge_rebate]) of
        #holiday{start_time = StartTime, end_time = EndTime} ->
            GoldSum = holiday_charge_rebate_data:get_const(rebate_gold_sum),
            Residue  = GoldSum - RebateGold,
            sys_conn:pack_send(28100, {StartTime, EndTime, Residue});
        _ ->
            sys_conn:pack_send(28100, {0, 0, 0})
    end.

%% @doc 点击日志上报(活动期间只上报一次)
-spec click_log(#role{}) -> {ok, #role{}} | {false, binary()}.
click_log(Role = #role{m_holiday_charge_rebate = MH = #m_holiday_charge_rebate{first_click = FirstClick}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_1047_charge_rebate, ?hd_91047_charge_rebate, ?hd_991047_charge_rebate]) of
        #holiday{} ->
            case FirstClick of
                ?false ->
                    log:save(join, {Role, ?LS("功能玩法"), ?LS("钻石返利")}),
                    NRole1 = Role#role{m_holiday_charge_rebate = MH#m_holiday_charge_rebate{first_click = ?true}},
                    {ok, NRole1};
                _ ->
                    {false, ?T("日志已上报")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 充值返利
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{m_holiday_charge_rebate = MH = #m_holiday_charge_rebate{rebate_gold = RebateGold, camp_id = CampId}}, #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_1047_charge_rebate, ?hd_91047_charge_rebate, ?hd_991047_charge_rebate]) of
        #holiday{camp_id = NewCampId} ->
            GoldSum = holiday_charge_rebate_data:get_const(rebate_gold_sum),
            case RebateGold < GoldSum of
                true ->
                    Pro = holiday_charge_rebate_data:get_const(rebate_pro),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    TrueGold = case (trunc(Gold * (Pro/1000)) + RebateGold) > GoldSum of
                                   true ->
                                       GoldSum - RebateGold;
                                   _ ->
                                       trunc(Gold * (Pro/1000))
                               end,
                    {Assets, Items} = format:split_assets_items([{?assets_gold, TrueGold}]),
                    NRole1 =
                    case NewCampId =:= CampId of
                        true ->
                            Role#role{m_holiday_charge_rebate = MH#m_holiday_charge_rebate{rebate_gold = RebateGold + TrueGold}};
                        _ ->
                            NNRole = Role#role{m_holiday_charge_rebate = MH#m_holiday_charge_rebate{rebate_gold = RebateGold + TrueGold, is_start = ?true, ext = [], camp_id = NewCampId}},
                            push_point(NNRole),
                            NNRole
                    end,
                    {ok, NRole2} = mail:add(NRole1, {?T("新年投资返还钻石"), ?T("亲爱的玩家，这是您在新年投资计划活动里充值返还的钻石，请查收！"), Assets, Items, ?LS("运营活动-元旦充值返利"), ?day_s(7) + date:unixtime()}),
                    push_base_info(NRole2),
                    {ok, NRole2};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.
