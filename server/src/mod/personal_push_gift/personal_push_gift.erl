%%----------------------------------------------------
%% 个推仓检礼包
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(personal_push_gift).
-export([
    init/0
    ,login/1
    ,push_base_info/1
    ,buy/2
    ,time_check/2
    ,calc_push_gift/2
]).
-export([
    gm_reset/1
    ,gm_set_rfm/4
    ,gm_get_rfm/1
    ,gm_fire_gift/2
    ,gm_warehouse_check/1
]).
-include("common.hrl").
-include("role.hrl").
-include("personal_push.hrl").
-include("charge.hrl").
-include("activity.hrl").

%% @doc 重置RFM礼包
gm_reset(Role = #role{m_personal_push = MR = #m_personal_push{}}) ->
    NRole = Role#role{m_personal_push = MR#m_personal_push{fire_type = [], fire_not_buy = [], fire_gift = []}},
    {ok, NRole}.

%% @doc 设置RFM
gm_set_rfm(Role = #role{m_charge = MC = #m_charge{}}, Time, Count, Money) ->
    NewChargeList = set_rfm(date:unixtime() - Time, Count, Money, [], Count),
    NRole = Role#role{m_charge = MC#m_charge{warehouse_charge_list = NewChargeList}},
    {ok, NRole}.

%% @doc 查看当前RFM
gm_get_rfm(#role{m_charge = #m_charge{warehouse_charge_list = ChargeList}}) ->
    ChargeDay = personal_push_data:get_const(charge_day),
    StartTime = date:unixtime() - ?day_s(ChargeDay),
    %% R分值
    IntervalChargeTime = case ChargeList of
                             [_ | _] ->
                                 lists:max([Time || {Time, _ChargeId, _Money} <- ChargeList]);
                             _ ->
                                 0
                         end,
    RecncyScore = calc_type_score(date:unixtime()- IntervalChargeTime, ?assess_type_recency),
    %% F分值
    ChargeTimes = [Time || {Time, _ChargeId, _Money} <- ChargeList, Time >= StartTime],
    FrequencyScore = calc_type_score(length(ChargeTimes), ?assess_type_frequency),
    %% M分值
    MoneySum = lists:sum([Money || {Time, _ChargeId, Money} <- ChargeList, Time >= StartTime]),
    MonetaryScore = calc_type_score(MoneySum, ?assess_type_monetary),
    ScoresRange = get_socres_range(RecncyScore, FrequencyScore, MonetaryScore),
    Money = personal_push_data:get_scores_to_money(ScoresRange),
    ?INFO("-----------58---~w-------------", [{ScoresRange, Money}]),
    [RecncyScore, FrequencyScore, MonetaryScore].

set_rfm(_Time, _Count, _Money, List, 0) ->
    List;
set_rfm(Time, Count, Money, List, 1) ->
    NewList = [{Time, Count, Money - Count + 1} |List],
    set_rfm(Time, Count, Money, NewList, 0);
set_rfm(Time, Count, Money, List, Num) ->
    NewList = [{Time, 0, 1} | List],
    set_rfm(Time, Count, Money, NewList, Num - 1).

%% @doc 激活RFM礼包
gm_fire_gift(Role = #role{m_personal_push = MPP = #m_personal_push{fire_type = FireTypeList, fire_gift = FireGiftList}}, SGiftId) ->
    Now = date:unixtime(),
    case personal_push_data:get_gift(SGiftId) of
        GiftData = #personal_push_gift_data{valid_time = ValidTime} ->
            NewGiftData = GiftData#personal_push_gift_data{over_time = Now + ValidTime, trigger_id = 21001},
            Fun = fun(Gift = #personal_push_gift_data{gift_id = GiftId, type_id = TypeId, over_time = OverTime, money = GiftMoney}, {Acc1, Acc3}) ->
                NewAcc1 = lists:keystore(TypeId, 1, Acc1, {TypeId, Now}),
                %% 重复触发礼包，如果已存在同类型同价格的礼包，将原礼包进度取最新的时间，限购次数+1（不能同时存在两个id不同，类型和价格相同的礼包）
                GiftList1 = [GiftL || GiftL = #personal_push_gift_data{type_id = TypeL, money = MoneyL} <- Acc3, TypeL =:= TypeId andalso MoneyL =:= GiftMoney],
                NewAcc3 =
                    case GiftList1 of
                        [OldGift = #personal_push_gift_data{gift_id = OldGiftId, limit_count = OldLimitCount} | _ ] ->
                            %% 到期清除礼包
                            set_time(OldGiftId, OverTime, Now),
                            lists:keystore(OldGiftId, #personal_push_gift_data.gift_id, Acc3, OldGift#personal_push_gift_data{limit_count = OldLimitCount + 1, over_time = OverTime});
                        _ ->
                            %% 到期清除礼包
                            set_time(GiftId, OverTime, Now),
                            lists:keystore(GiftId, #personal_push_gift_data.gift_id, Acc3, Gift)
                    end,
                {NewAcc1, NewAcc3}
            end,
            {NewFireTypeList, NewFireGiftList} = lists:foldl(Fun, {FireTypeList, FireGiftList}, [NewGiftData]),
            NewRole = Role#role{m_personal_push = MPP#m_personal_push{fire_type = NewFireTypeList, fire_gift = NewFireGiftList}},
            set_ico(NewRole),
            push_flag(NewRole),
            push_base_info(NewRole),
            {ok, NewRole};
        _ ->
            {false, ?T("找不到礼包")}
    end.

%% @doc 匹配仓检ID
gm_warehouse_check(Role = #role{m_personal_push = #m_personal_push{}}) ->
    %% 清空上次仓检的权重列表
    put(warehouse_check, []),
    %% 清空上次计算时各条件的值
    put(warehouse_cond_value, []),
    IdList = personal_push_data:get_cond_id_list(),
    List = do_gm_warehouse_check(Role, IdList, []),
    ValueList = util:get(warehouse_cond_value, []),
    ?INFO("---------warehouse_cond_value:~w", [ValueList]),
    ?INFO("---------List:~w", [List]),
    List.

do_gm_warehouse_check(_Role, [], Acc) ->
    Acc;
do_gm_warehouse_check(Role, [Id | Others], Acc) ->
    {WarehouseCond, _DWeight} = personal_push_data:get_warehouse_cond(Id),
    case warehouse_check:check(WarehouseCond, Role) of
        true ->
            do_gm_warehouse_check(Role, Others, [Id | Acc]);
        _ ->
            do_gm_warehouse_check(Role, Others, Acc)
    end.



%% @doc 初始化
-spec init() -> #m_personal_push{}.
init() -> #m_personal_push{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Now = date:unixtime(),
    set_time(Role, Now),
    set_ico(Role),
    {ok, Role}.

%% 图标状态处理
set_ico(#role{m_personal_push = #m_personal_push{fire_gift = []}}) ->
    activity_self:set_activity(?activity_icon_personal_push, ?activity_status_end, []);
set_ico(#role{m_personal_push = #m_personal_push{fire_gift = List}}) ->
    List1 = [Gift || Gift = #personal_push_gift_data{limit_count = LimitCount, buy_count = BuyCount} <- List, BuyCount < LimitCount],
    case List1 of
        [_ | _] ->
            EndTime = lists:min([OverTime || #personal_push_gift_data{over_time = OverTime} <- List1]),
            activity_self:set_activity(?activity_icon_personal_push, ?activity_status_start, [EndTime]);
        _ ->
            activity_self:set_activity(?activity_icon_personal_push, ?activity_status_end, [])
    end.

set_time(#role{m_personal_push = #m_personal_push{fire_gift = List}}, Now) ->
    set_time(List, Now);
set_time([], _Now) -> ok;
set_time([#personal_push_gift_data{gift_id = Id, over_time = EndTime} | List], Now) ->
    set_time(Id, EndTime, Now),
    set_time(List, Now).
set_time(Id, EndTime, Now) ->
    Time = max(1, EndTime - Now),
    role:set_ms_timer({personal_push_gift, Id}, Time * 1000, {?MODULE, time_check, [Id]}).

%% @doc 定时器处理
-spec time_check(#role{}, pos_integer()) -> {ok, #role{}}.
time_check(Role = #role{m_personal_push = MMP = #m_personal_push{fire_gift = List, fire_not_buy = FireNotBuyList}}, Id) ->
    %% 未购买过的礼包保存触发时间
    NewFireNotBuyList = case lists:keyfind(Id, #personal_push_gift_data.gift_id, List) of
                            #personal_push_gift_data{buy_count = BuyCount, over_time = OverTime, valid_time = ValidTime} when BuyCount =:= 0 ->
                                [{Id, OverTime - ValidTime} | FireNotBuyList];
                            _ ->
                                FireNotBuyList
                        end,
    NewList = lists:keydelete(Id, #personal_push_gift_data.gift_id, List),
    NewRole = Role#role{m_personal_push = MMP#m_personal_push{fire_gift = NewList, fire_not_buy = NewFireNotBuyList}},
    set_ico(NewRole),
    push_base_info(NewRole),
    {ok, NewRole}.

%% @doc 礼包基本信息
push_base_info(#role{m_personal_push = #m_personal_push{fire_gift = List}}) ->
    Fun = fun(#personal_push_gift_data{gift_id = GiftId, charge_id = ChargeId, limit_count = LimitCount, costly_num = CostlyNum, award = Award, over_time = OverTime, buy_count = BuyCount, trigger_id = Trigger}, Acc) ->
        Desc = personal_push_data:get_trigger_desc(Trigger),
        [{GiftId, ChargeId, LimitCount, CostlyNum, Award, OverTime, BuyCount, Desc} | Acc]
    end,
    CliInfo = lists:foldl(Fun, [], List),
    sys_conn:pack_send(28900, {CliInfo}),
    ok.

%% @doc 主动推送是否有触发礼包
push_flag(#role{m_personal_push = #m_personal_push{fire_gift = List}}) ->
    case List of
        [_ | _] ->
            sys_conn:pack_send(28901, {?true});
        _ ->
            skip
    end,
    ok.

%% @doc 购买个推仓检礼包
-spec buy(#role{}, map()) -> {ok, #role{}}.
buy(Role = #role{m_personal_push = #m_personal_push{fire_gift = FireList}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money}) ->
    case lists:keyfind(PackageId, #personal_push_gift_data.charge_id, FireList) of
        Gift = #personal_push_gift_data{gift_id = GiftId, money = GiftMoney, limit_count = LimitCount, buy_count = BuyCount, award = Award, trigger_id = TriggerId} when GiftMoney == Money ->
            case BuyCount < LimitCount of
                true ->
                    Gain = format:val_to_gain(Award, personal_push_gift_award),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole1 = #role{m_personal_push = MMP}} ->
                            log:log_gain(Gain, Role, NRole1, ?LS("运营活动_个推仓检礼包"), util:fbin("购买礼包id:~w", [GiftId])),
                            NewGift = Gift#personal_push_gift_data{buy_count = BuyCount + 1},
                            NewFireList = case (BuyCount + 1) >= LimitCount of
                                              true ->
                                                  lists:keydelete(GiftId, #personal_push_gift_data.gift_id, FireList);
                                              _ ->
                                                  lists:keystore(GiftId, #personal_push_gift_data.gift_id, FireList, NewGift)
                                          end,
                            NewRole = NRole1#role{m_personal_push = MMP#m_personal_push{fire_gift = NewFireList}},
                            log:save(task, {NewRole, 1, GiftId, util:fbin(?LS("~w-~w"), [GiftId, Money]), 110, ?LS("RFM个推礼包"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                            log:save(task, {NewRole, 1, TriggerId, util:fbin(?LS("~w-~w"), [TriggerId, Money]), 111, ?LS("RFM个推礼包_推送条件"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                            push_base_info(NewRole),
                            set_ico(NewRole),
                            {ok, NewRole};
                        _ ->
                            ?ERR("~w领取个推仓检礼包~w失败", [{Role#role.id, Role#role.name}, PackageId]),
                            {ok, Role}
                    end;
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_个推仓检礼包"), util:fbin("个推仓检礼包充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 计算推送礼包
calc_push_gift(Role = #role{m_personal_push = MPP = #m_personal_push{fire_type = FireTypeList, fire_gift = FireGiftList}}, Cond) ->
    %% 清空上次仓检的权重列表
    put(warehouse_check, []),
    %% 清空上次计算时各条件的值
    put(warehouse_cond_value, []),
    %% 获取触发器对应的礼包类型
    {TriggerId, GiftTypeList} = personal_push_data:get_gift_type_list(Cond),
    %% 计算金额
    Money = calc_push_money(Role),
    %% 计算符合开启条件的礼包权重
    GiftList = calc_gift_list(Role, GiftTypeList, Money, TriggerId),
    GiftIdList = [Gid || #personal_push_gift_data{gift_id = Gid} <- GiftList],
    case GiftList of
        [_ | _] ->
            ?INFO("玩家:~ts，id:~w,匹配到礼包:~w，金额；~w, 触发器id:~w", [Role#role.name, Role#role.id, GiftIdList, Money, TriggerId]),
            Now = date:unixtime(),
            Fun = fun(Gift = #personal_push_gift_data{gift_id = GiftId, type_id = TypeId, over_time = OverTime, money = GiftMoney}, {Acc1, Acc3}) ->
                NewAcc1 = lists:keystore(TypeId, 1, Acc1, {TypeId, Now}),
                %% 重复触发礼包，如果已存在同类型同价格的礼包未买满，将原礼包进度取最新的时间，限购次数+1（不能同时存在两个类型和价格相同的礼包）
                GiftList1 = [GiftL || GiftL = #personal_push_gift_data{type_id = TypeL, money = MoneyL, buy_count = BuyCountL, limit_count = LimitCountL} <- Acc3, TypeL =:= TypeId andalso MoneyL =:= GiftMoney andalso BuyCountL < LimitCountL],
                NewAcc3 =
                case GiftList1 of
                    [OldGift = #personal_push_gift_data{gift_id = OldGiftId, limit_count = OldLimitCount} | _ ] ->
                        %% 到期清除礼包
                        ?INFO("玩家:~ts，id:~w,增加旧礼包~w限购次数，旧次数:~w", [Role#role.name, Role#role.id, OldGiftId, OldLimitCount]),
                        log:save(task, {Role, 0, OldGiftId, util:fbin(?LS("~w-~w"), [OldGiftId, Money]), 110, ?LS("RFM个推礼包"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                        set_time(OldGiftId, OverTime, Now),
                        lists:keystore(OldGiftId, #personal_push_gift_data.gift_id, Acc3, OldGift#personal_push_gift_data{limit_count = OldLimitCount + 1, over_time = OverTime});
                    _ ->
                        %% 到期清除礼包
                        ?INFO("玩家:~ts，id:~w,增加新礼包：~w", [Role#role.name, Role#role.id, GiftId]),
                        log:save(task, {Role, 0, GiftId, util:fbin(?LS("~w-~w"), [GiftId, Money]), 110, ?LS("RFM个推礼包"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                        set_time(GiftId, OverTime, Now),
                        lists:keystore(GiftId, #personal_push_gift_data.gift_id, Acc3, Gift)
                end,
                log:save(task, {Role, 0, TriggerId, util:fbin(?LS("~w-~w"), [TriggerId, Money]), 111, ?LS("RFM个推礼包_推送条件"), util:fbin(?LS("lev:~w,power:~w"), [Role#role.lev, Role#role.power])}),
                {NewAcc1, NewAcc3}
            end,
            {NewFireTypeList, NewFireGiftList} = lists:foldl(Fun, {FireTypeList, FireGiftList}, GiftList),
            NewRole = Role#role{m_personal_push = MPP#m_personal_push{fire_type = NewFireTypeList, fire_gift = NewFireGiftList}},
            set_ico(NewRole),
            push_flag(NewRole),
            push_base_info(NewRole),
            NewRole;
        _ ->
            Role
    end.

%% @doc 计算符合开启条件的礼包,取类型CD时间外的、其他各类型权重最大的礼包
%% （已推送过的礼包未购买时会保存标记，一定时间内排序时不参与。若所有礼包都被标记，则忽视这个标记，取原礼包列表排序）。
-spec calc_gift_list(#role{}, list(), pos_integer(), pos_integer()) -> list().
calc_gift_list(Role = #role{m_personal_push = #m_personal_push{fire_type = FireTypeList}}, GiftTypeList, Money, TriggerId) ->
    Now = date:unixtime(),
    %% 计算各类型权重最大的礼包
    Fun = fun(TypeId, Acc) ->
        CdTime = personal_push_data:get_type_cd(TypeId),
        LastFireTime = list_util:keyfind(TypeId, FireTypeList, 0),
        case (Now - LastFireTime) >= CdTime of
            true ->
                TypeGiftList = personal_push_data:get_gift_list({TypeId, Money}),
                case do_calc_gift_weight(Role, TypeGiftList, Now, TriggerId, []) of
                    {ok, Gift}  ->
                        [Gift | Acc];
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    AllGiftList = lists:foldl(Fun, [], GiftTypeList),
    AllGiftList.

do_calc_gift_weight(_Role = #role{m_personal_push = #m_personal_push{fire_not_buy = FireNotBuyList}}, [], Now, TriggerId, GiftWeightList) ->
    case GiftWeightList of
        [_ | _] ->
            NotBuyDay = personal_push_data:get_const(fire_not_buy_day),
            Fun = fun({Gift = #personal_push_gift_data{gift_id = GiftId}, Weight}, Acc) ->
                LastBotBuyTime = list_util:keyfind(GiftId, FireNotBuyList, 0),
                Flag = (Now - LastBotBuyTime) >= ?day_s(NotBuyDay),     %% 触发礼包未购买，N天内不重复触发该礼包
                case Flag of
                    true ->
                        [{Gift, Weight} | Acc];
                    _ ->
                        Acc
                end
            end,
            GiftWeightList1 = lists:foldl(Fun, [], GiftWeightList),
            GiftWeightList2 = case GiftWeightList1 of
                                  [_ | _] ->
                                      GiftWeightList1;
                                  _ ->    %% 若筛查结果为空，则忽略此条件取原列表
                                      GiftWeightList
                              end,
            [{GiftData = #personal_push_gift_data{valid_time = ValidTime}, _} | _] = list_util:keyresort(2, GiftWeightList2),
            NewGiftData = GiftData#personal_push_gift_data{over_time = Now + ValidTime, trigger_id = TriggerId},
            {ok, NewGiftData};
        _ ->
            false
    end;
do_calc_gift_weight(Role, [Gift = #personal_push_gift_data{open_cond = OpenCond, warehouse_id = WareHouseIdList} | Others], Now, TriggerId, GiftWeightList) ->
    case role_misc:check_open_cond(OpenCond, Role) of
        true ->
            Weight = warehouse_check_weight(Role, WareHouseIdList, 0),
            do_calc_gift_weight(Role, Others, Now, TriggerId, [{Gift, Weight} | GiftWeightList]);
        _ ->
            do_calc_gift_weight(Role, Others, Now, TriggerId, GiftWeightList)
    end.

%% 进行仓检，计算权重(为了避免重复计算，将已计算好的仓检id及对应权重保存起来)
warehouse_check_weight(_Role, [], Acc) ->
    Acc;
warehouse_check_weight(Role, [Id | Others], Acc) ->
    WeightList = util:get(warehouse_check, []),
    {Weight, NewWeightList} = case lists:keyfind(Id, 1, WeightList) of
                 {Id, LWeight} ->
                     {LWeight, WeightList};
                 _ ->
                     {WarehouseCond, DWeight} = personal_push_data:get_warehouse_cond(Id),
                     case warehouse_check:check(WarehouseCond, Role) of
                         true ->
                             {DWeight, lists:keystore(Id, 1, WeightList, {Id, DWeight})};
                         _ ->
                             {0, lists:keystore(Id, 1, WeightList, {Id, 0})}
                     end
             end,
    put(warehouse_check, NewWeightList),
    warehouse_check_weight(Role, Others, Acc + Weight).

%% @doc 计算礼包金额
-spec calc_push_money(#role{}) -> pos_integer().
calc_push_money(#role{m_charge = #m_charge{warehouse_charge_list = ChargeList}}) ->
    ChargeDay = personal_push_data:get_const(charge_day),
    StartTime = date:unixtime() - ?day_s(ChargeDay),
    %% R分值
    IntervalChargeTime = case ChargeList of
                             [_ | _] ->
                                 lists:max([Time || {Time, _ChargeId, _Money} <- ChargeList]);
                             _ ->
                                 0
                         end,
    RecncyScore = calc_type_score(date:unixtime()- IntervalChargeTime, ?assess_type_recency),
    %% F分值
    ChargeTimes = [Time || {Time, _ChargeId, _Money} <- ChargeList, Time >= StartTime],
    FrequencyScore = calc_type_score(length(ChargeTimes), ?assess_type_frequency),
    %% M分值
    MoneySum = lists:sum([Money || {Time, _ChargeId, Money} <- ChargeList, Time >= StartTime]),
    MonetaryScore = calc_type_score(MoneySum, ?assess_type_monetary),
    ScoresRange = get_socres_range(RecncyScore, FrequencyScore, MonetaryScore),
    Money = personal_push_data:get_scores_to_money(ScoresRange),
    Money.

%% @doc 计算匹配区间
get_socres_range(RecncyScore, FrequencyScore, MonetaryScore) ->
    List = personal_push_data:get_score_range(),
    do_get_socres_range(RecncyScore, FrequencyScore, MonetaryScore, List).

do_get_socres_range(_RecncyScore, _FrequencyScore, _MonetaryScore, []) ->
    {};
do_get_socres_range(RecncyScore, FrequencyScore, MonetaryScore, [Range | Others]) ->
    [{Min1, Max1}, {Min2, Max2}, {Min3, Max3}] = Range,
    Flag1 = RecncyScore >= Min1 andalso RecncyScore =< Max1,
    Flag2 = FrequencyScore >= Min2 andalso FrequencyScore =< Max2,
    Flag3 = MonetaryScore >= Min3 andalso MonetaryScore =< Max3,
    case Flag1 =:= true andalso Flag2 =:= true andalso Flag3 =:= true of
        true ->
            Range;
        _ ->
            do_get_socres_range(RecncyScore, FrequencyScore, MonetaryScore, Others)
    end.

%% @doc 计算类型分值
calc_type_score(Value, Type) ->
    List = personal_push_data:get_rfm_list(Type),
    do_calc_type_score(Value, List).

do_calc_type_score(_Value, []) ->
    1;
do_calc_type_score(Value, [{Score, Min, Max} | Others]) ->
    case Value >= Min andalso Value =< Max of
        true ->
            Score;
        _ ->
            do_calc_type_score(Value, Others)
    end.



