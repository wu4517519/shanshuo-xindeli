%%----------------------------------------------------
% 充值
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule_charge).
-export([
    qry/2
    ,take/4
    ,fire/3
    ,zero_flush/2
    ,buy/2
    ,apply_broadcast/2
    ,is_holiday_charge/2
]).
-export([
    gm_open_hd_1008_charge_fund/3
]).

-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("var.hrl").
-include("log.hrl").
-include("charge.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("say.hrl").

%% 手动激活成长基金
gm_open_hd_1008_charge_fund(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1008_charge_fund, reward = Reward}, Role = #role{lev = NLev}, #evt_pay{info = #{package_id := PackageId}}) ->
    case lists:keyfind(PackageId, 1, Reward) of
        {PackageId, RewardList} ->
            {IsActivate0, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            case IsActivate0 > 0 of
                false ->
                    IsActivate = 1,
                    Fun =
                        fun(I, L) ->
                            Aim = element(1, I),
                            case lists:keyfind(Aim, 1, GetAimList) of
                                false when NLev >= Aim -> [{Aim, ?holiday_status_act} | L];
                                false -> L;
                                Temp -> [Temp|L]
                            end
                        end,
                    NewGetAimList = lists:foldl(Fun, [], RewardList),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, Role, {IsActivate, NewGetAimList}, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    log:save(custom, {NewRole, <<"invest-plan">>, [{msg,?LS("手动处理成长基金激活")}] }),
                    notice:alert(?T("购买成功")),
                    {ok, NewRole};
                _ ->
                    {false, ?T("执行失败")}
            end;
        _ ->
            {false, ?T("执行失败2")}
    end.

%% @doc 客户端调用充值sdk前会先请求能否充值
-spec is_holiday_charge(#role{}, pos_integer()) -> true | false.
is_holiday_charge(Role, ChargeId) ->
    %% 需要判断的活动id
    HolidayLists = [?hd_1029_charge_gift],
    check_can_charge(Role, ChargeId, HolidayLists).
check_can_charge(_Role, _ChargeId, []) -> true;
check_can_charge(Role, ChargeId, [Id | Ids]) ->
    case check_can_charge(Role, ChargeId, Id) of
        false -> false;
        true -> check_can_charge(Role, ChargeId, Ids)
    end;
check_can_charge(Role, ChargeId, Id) ->
    case holiday_lib:get_open_holiday(Role, Id) of
        #holiday{camp_id = CampId, bid = Bid, reward = Reward} ->
            case lists:keyfind(ChargeId, 2, Reward) of
                {Aim, _, LimitNum, _BuyPrice, _Price, _Items, _AimStr, _GiftTitle} ->
                    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
                    TargetVal = list_util:keyfind(Aim, GetAimList, 0),
                    case TargetVal >= LimitNum of
                        true ->
                            ?ERR("[~ts]直购礼包重复购买:~w", [Role#role.name, {CampId, ChargeId}]),
                            false;
                        _ ->
                            true
                    end
            end;
        _ ->
            %% @todo 活动未开启时，无法判断充值id是否该活动 目前无法处理这种情况
            true
    end.

%% @doc 查询活动数据
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().

qry(#holiday{tbid = ?hd_1003_charge_invest, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [{_PackageId, Reward}], cli_reward = CliReward, item_effect = ItemEff}, Role) -> %% 投资计划
    {AccVal, GetAimList} =
        case holiday_lib:get_tv_val(CampId, Bid, Role) of
            {AccVal0, L0} -> {AccVal0, L0};
            L0 -> {0, L0}
        end,
    Now = date:unixtime(),
    Fun =
        fun({Aim, Items, AimStr}) ->
            Status =
                case lists:keyfind(Aim, 1, GetAimList) of
                    {_, S} -> S;
                    false -> ?holiday_status_not
                end,
            {Aim, ?l2b(AimStr), Status, holiday_lib:to_client_item(Items), []};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), AccVal, RewardData, ItemEff, [], CliReward, RankList};
qry(Holiday = #holiday{tbid = ?hd_1004_super_gift, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Rewards, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, Conds, Loss, AimRewards, AimStr}, Acc) ->
                AimStatus =
                    case lists:member(Aim, GetAimList) of
                        true -> ?holiday_status_after;
                        _ ->
                            case holiday_rule:check_cfg_conds(Role, Holiday, #{}, Conds) of
                                ok ->
                                    case Loss of % 购买的不显示红点
                                        [_ | _] -> ?holiday_status_not;
                                        _ -> ?holiday_status_act
                                    end;
                                _ -> ?holiday_status_not
                            end
                    end,
                LossLen = length(Loss),
                ItemValList = lists:reverse(format:item_to_val(Loss ++ AimRewards)),
                CondValL = holiday_rule:make_cfg_cond_ext(Conds),
                AimExt = [{?holiday_ext_reward_len, LossLen, <<>>}],
                Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, CondValL ++ AimExt},
                [Data | Acc];
           (Unknow, Acc) ->
                ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
                Acc
        end,
    AimList = lists:foldr(F, [], Rewards),
    RankList = [],
    ArgList = [],
    {max(0, EndTime - Now), 0, AimList, ItemEff, ArgList, CliReward, RankList};
qry(#holiday{tbid = ?hd_1005_charge_acc, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Rewards, cli_reward = CliReward, item_effect = ItemEff, start_time = ST}, Role) ->
    Now = date:unixtime(),
    Day = date:day_diff(ST, Now) + 1,
    DayPayAcc = var:get_list_val(Role, day, ?var_day_hd_1005_charge_acc, CampId, 0),
    {TypeDayList, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, Type, Target, TargetVal, AimRewards, AimStr}, Acc) ->
                {GetAimList, GainRewards} =
                    case Type of %% 1:每日累计充值金额，2：达到累计充值的天数
                        1 ->
                            TmpAimRewards =
                                case lists:keyfind(Day, 1, AimRewards) of
                                    {_Day, AimRewardsCfg} -> AimRewardsCfg;
                                    _ ->
                                        ?ERR("[~ts][Bid:~w][CampId:~w]活动奖励配置[Day:~w][Aim:~w][Cfg:~w]有误", [Role#role.name, Bid, CampId, Day, Aim, AimRewards]),
                                        []
                                end,
                            case lists:keyfind(Day, 1, TypeDayList) of
                                {Day, DayList} -> {DayList, TmpAimRewards};
                                _ -> {[], TmpAimRewards}
                            end;
                        _ -> {TypeAccList, AimRewards}
                    end,
                {Count, AimStatus} =
                    case lists:keyfind(Aim, 1, GetAimList) of
                        {Aim, TmpCount, TmpAimStatus} -> {TmpCount, TmpAimStatus};
                        _ -> {0, ?holiday_status_not}
                    end,
                ItemValList = lists:reverse(format:item_to_val(GainRewards)),
                %% 1:每日累计充值金额，2：达到累计充值的天数
                AimExt = [{?holiday_ext_type, Type, <<>>}, {?holiday_ext_target, Target, <<>>},
                          {?holiday_ext_target_val, TargetVal, <<>>}, {?holiday_ext_count, Count, <<>>}
                ],
                Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt},
                [Data | Acc];
           (Unknow, Acc) ->
                ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
                Acc
        end,
    AimList = lists:foldr(F, [], Rewards),
    RankList = [],
    ArgList = [{1, DayPayAcc, <<>>}],
    {max(0, EndTime - Now), 0, AimList, ItemEff, ArgList, CliReward, RankList};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Rewards, cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid =:= ?hd_1026_charge_sale orelse TBid =:= ?hd_1035_charge_sale orelse TBid =:= ?hd_1039_mergesrv_sale orelse TBid == ?hd_1048_charge_sale ->
    Now = date:unixtime(),
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, Price, AimRewards, AccLimit, AimStr, OldPrice, Sort}, Acc) ->  %% 这里加了个排序
            {AimStatus, LimitArgs} =
                case lists:keyfind(Aim, 1, GetAimList) of
                    {Aim, _, AccCount} when AccCount =/= 0  ->
                        List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, AccCount, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                        {util:if_true(AccCount >= AccLimit, ?holiday_status_after, ?holiday_status_not), List};
                    false when Price =:= 0 ->
                        {?holiday_status_act, []};
                    false when AccLimit =/= 0 ->
                        List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, 0, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                        {?holiday_status_not, List};
                    _ ->
                        {?holiday_status_not, []}
                end,
            AimExt = [{?holiday_ext_sort, Sort, <<>>}, {?holiday_ext_reward_len, 0, <<>>}, {?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
            ItemValList = lists:reverse(format:item_to_val(AimRewards)),
            Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt ++ LimitArgs},
            [Data | Acc];
        ({Aim, Price, AimRewards, AccLimit, AimStr, OldPrice}, Acc) ->
                {AimStatus, LimitArgs} =
                    case lists:keyfind(Aim, 1, GetAimList) of
                        {Aim, _, AccCount} when AccCount =/= 0  ->
                            List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, AccCount, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                            {util:if_true(AccCount >= AccLimit, ?holiday_status_after, ?holiday_status_not), List};
                        false when Price =:= 0 ->
                            {?holiday_status_act, []};
                        false when AccLimit =/= 0 ->
                            List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, 0, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                            {?holiday_status_not, List};
                        _ ->
                            {?holiday_status_not, []}
                    end,
                AimExt = [{?holiday_ext_reward_len, 0, <<>>}, {?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
                ItemValList = lists:reverse(format:item_to_val(AimRewards)),
                Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt ++ LimitArgs},
                [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
    end,
    AimList = lists:foldl(F, [], Rewards),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, []};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Rewards, cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid =:= ?hd_1006_charge_sale ->
    Now = date:unixtime(),
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, Price, AimRewards, AccLimit, AimStr, OldPrice, IconId}, Acc) ->  %% 这里加了客户端图标id(这个活动移到了商业区，理论上所有礼包都要配置图标id)
        {AimStatus, LimitArgs} =
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, _, AccCount} when AccCount =/= 0  ->
                    List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, AccCount, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                    {util:if_true(AccCount >= AccLimit, ?holiday_status_after, ?holiday_status_not), List};
                false when Price =:= 0 ->
                    {?holiday_status_act, []};
                false when AccLimit =/= 0 ->
                    List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, 0, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                    {?holiday_status_not, List};
                _ ->
                    {?holiday_status_not, []}
            end,
        AimExt = [{?holiday_ext_icon_res_id, IconId, <<>>}, {?holiday_ext_reward_len, 0, <<>>}, {?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
        ItemValList = lists:reverse(format:item_to_val(AimRewards)),
        Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt ++ LimitArgs},
        [Data | Acc];
        ({Aim, Price, AimRewards, AccLimit, AimStr, OldPrice}, Acc) ->
            {AimStatus, LimitArgs} =
                case lists:keyfind(Aim, 1, GetAimList) of
                    {Aim, _, AccCount} when AccCount =/= 0  ->
                        List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, AccCount, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                        {util:if_true(AccCount >= AccLimit, ?holiday_status_after, ?holiday_status_not), List};
                    false when Price =:= 0 ->
                        {?holiday_status_act, []};
                    false when AccLimit =/= 0 ->
                        List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, 0, <<>>}, {?holiday_ext_limit_type, 1, <<>>}],
                        {?holiday_status_not, List};
                    _ ->
                        {?holiday_status_not, []}
                end,
            AimExt = [{?holiday_ext_reward_len, 0, <<>>}, {?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
            ItemValList = lists:reverse(format:item_to_val(AimRewards)),
            Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt ++ LimitArgs},
            [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
        end,
    AimList = lists:foldl(F, [], Rewards),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, []};
qry(#holiday{tbid = ?hd_1007_charge_loss_gold, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Rewards, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    {LossAccList, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, AssetsId, AimLoss, AimRewards, AimStr}, Acc) ->
                Loss = get_loss_tbid_1007(AssetsId, LossAccList),
                AimStatus = case lists:keyfind(Aim, 1, GetAimList) of
                                {_, S} -> S;
                                _ -> ?holiday_status_not
                            end,
                AimExt = [{?holiday_ext_target, AimLoss, <<>>}, {?holiday_ext_target_val, Loss, <<>>}],
                ItemValList = format:item_to_val(AimRewards),
                Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt},
                [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
    end,
    AimList = lists:foldr(F, [], Rewards),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, []};
qry(#holiday{tbid = ?hd_1008_charge_fund, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [{_PackageId, Reward}], cli_reward = CliReward, item_effect = ItemEff}, Role) -> %% 成长基金
    {AccVal, GetAimList} =
        case holiday_lib:get_tv_val(CampId, Bid, Role) of
            {AccVal0, L0} -> {AccVal0, L0};
            L0 -> {0, L0}
        end,
    Now = date:unixtime(),
    Fun =
        fun({Aim, Items, AimStr}) ->
            Status =
                case lists:keyfind(Aim, 1, GetAimList) of
                    {_, S} -> S;
                    false -> ?holiday_status_not
                end,
            {Aim, ?l2b(AimStr), Status, holiday_lib:to_client_item(Items), []};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), AccVal, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_1009_charge_back, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) -> %% 充值返利
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({Aim, Max, RmbL, _IdL, Items, AimStr}) ->
            {Status, HasNum, CanNum, _OutL} =
                case lists:keyfind(Aim, 1, GetAimList) of
                    {_, N1, N2, L0} when N1 >= Max -> {?holiday_status_after, N1, N2, L0};
                    {_, N1, N2, L0} when N2 > 0 -> {?holiday_status_act, N1, N2, L0};
                    {_, N1, N2, L0} -> {?holiday_status_not, N1, N2, L0};
                    false -> {?holiday_status_not, 0, 0, []}
                end,
            CliOutItems = [], %% [{?holiday_ext_charge_back_out_item, ItemBid, <<>>} || {ItemBid,_N} <- OutL],
            CliRmbL = [{?holiday_ext_charge_back_rmb, Rmb, <<>>} || Rmb <- RmbL],
            AimArgs = [
                {?holiday_ext_charge_back_max_num, Max, <<>>}
                ,{?holiday_ext_charge_back_has_num, HasNum, <<>>}
                ,{?holiday_ext_charge_back_can_num, CanNum, <<>>}
                | CliOutItems ++ CliRmbL
            ],
            CliItems = [{ItemBid, ItemNum} || {ItemBid, ItemNum, _Rand, _CanOutNum, _IsNotice, _OutMax} <- Items],
            {Aim, ?l2b(AimStr), Status, CliItems, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [{Reward, Str}], cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid == ?hd_1011_charge_login orelse TBid == ?hd_1024_charge_login orelse TBid == ?hd_1025_charge_login orelse TBid == ?hd_1027_charge_login orelse TBid == ?hd_1040_mergesrv_login -> %% 节日登录
    {Day, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({Aim, Items, AimStr}) ->
            Status = list_util:keyfind(Aim, GetAimList, 0),
            {Aim, ?l2b(AimStr), Status, Items, []};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [
        {?holiday_ext_charge_charge_str, 0, ?l2b(Str)}
    ],
    RankList = [],
    {max(0, EndTime - Now), Day, RewardData, ItemEff, Args, CliReward, RankList};
qry(#holiday{tbid = ?hd_1012_charge_charge, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) -> %% 节日登录
    {DoNumList, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({Aim, _Min, _Max, Items, AimStr, LimitNum}) ->
            AwardNum = list_util:keyfind(Aim, GetAimList, 0),
            DoNum = list_util:keyfind(Aim, DoNumList, 0),
            AimArgs = [
                {?holiday_ext_limit_num, LimitNum, <<>>}
                ,{?holiday_ext_count, DoNum, <<>>}
                ,{?holiday_ext_charge_do_count, AwardNum, <<>>}
            ],
            Status = case DoNum >= LimitNum of
                true ->
                    ?holiday_status_after;
                _ ->
                    util:if_true(AwardNum > 0, ?holiday_status_act, ?holiday_status_not)
            end,
            {Aim, ?l2b(AimStr), Status, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(Holiday = #holiday{tbid = ?hd_1013_charge_acc}, Role) ->
    holiday_rule:qry(Holiday, Role);
qry(#holiday{tbid = ?hd_1014_charge_sale_star, camp_id = CampId, aim_title = AimTitle, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) -> %% 升星直购
    Now = date:unixtime(),
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, OldPrice, Price, Rewards, AimStr}, Acc) ->
            AimStatus = case lists:member(Aim, GetAimList) of
                            true ->
                                ?holiday_status_after;
                            _ ->
                                ?holiday_status_not
                        end,
            ItemValList = lists:reverse(format:item_to_val(Rewards)),
            AimArgs = [{?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
            Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimArgs},
            [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
        end,
    RankList = [],
    AimList = lists:foldr(F, [], Reward),
    IntArg = (catch binary_to_integer(AimTitle)),
    IntArgs = case is_integer(IntArg) of
                  true -> [{?holiday_int_args_aim_title, IntArg, <<>>}];
                  _ -> []
              end,
    {max(0, EndTime - Now), 0, AimList, ItemEff, IntArgs, CliReward, RankList};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid =:= ?hd_1015_charge_sale orelse TBid =:= ?hd_1016_charge_sale orelse TBid =:= ?hd_1017_charge_sale orelse TBid =:= ?hd_1018_charge_sale
    orelse TBid =:= ?hd_1019_charge_sale orelse TBid =:= ?hd_1020_charge_sale -> %% 小额直购
    Now = date:unixtime(),
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, OldPrice, Price, Rewards, AimStr}, Acc) ->
            AimStatus = case lists:member(Aim, GetAimList) of
                            true ->
                                ?holiday_status_after;
                            _ ->
                                ?holiday_status_not
                        end,
            ItemValList = lists:reverse(format:item_to_val(Rewards)),
            AimArgs = [{?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
            Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimArgs},
            [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
        end,
    RankList = [],
    AimList = lists:foldr(F, [], Reward),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_1021_accumulate_day, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) -> %% 积天豪礼
    Now = date:unixtime(),
    {_, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, _NeedCharge, Rewards, AimStr}, Acc) ->
        Status = list_util:keyfind(Aim, GetAimList, 0),
        AimArgs = [],
        Data = {Aim, ?l2b(AimStr), Status, Rewards, AimArgs},
        [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
        end,
    RankList = [],
    AimList = lists:foldr(F, [], Reward),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, RankList};
qry(Holiday = #holiday{tbid = ?hd_1045_rmb_charge_acc, reward = [DefaultReward, ChannelReward]}, Role = #role{reg_channel = RegChannel, channel = Channel}) ->
    Reward = case lists:keyfind(Channel, 1, ChannelReward) of
                 {_, RewardT} when RegChannel == Channel -> RewardT;  %% 有这个平台的特殊奖励
                 _ -> DefaultReward  %% 没有则用默认的
             end,
    NewHoliday = Holiday#holiday{reward = Reward},
    holiday_rule:qry(NewHoliday, Role);
qry(Holiday = #holiday{tbid = TBid}, Role) when TBid =:= ?hd_1022_rmb_charge_acc orelse TBid =:= ?hd_1028_rmb_charge_acc orelse TBid =:= ?hd_1052_rmb_charge_acc orelse TBid =:= ?hd_1054_rmb_charge_acc ->
    holiday_rule:qry(Holiday, Role);
qry(Holiday = #holiday{tbid = ?hd_1023_loss_gold}, Role) ->
    holiday_rule:qry(Holiday, Role);
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid == ?hd_1029_charge_gift -> %% 新服限购
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({Aim, ChargeId, LimitNum, BuyPrice, Price, Items, AimStr, GiftTitle}) ->
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            AimArgs = [
                {?holiday_ext_old_price, Price, <<>>}
                ,{?holiday_ext_price, BuyPrice, <<>>}
                ,{?holiday_ext_target, LimitNum, <<>>}
                ,{?holiday_ext_target_val, TargetVal, <<>>}
                ,{?holiday_ext_charge_id, ChargeId, <<>>}
                ,{?holiday_ext_title, 0, ?l2b(GiftTitle)}
            ],
            {Aim, ?l2b(AimStr), 0, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, Args, CliReward, RankList};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid == ?hd_1030_charge_gift orelse TBid == ?hd_1033_charge_gift orelse TBid == ?hd_1034_charge_gift orelse TBid == ?hd_1043_charge_gift -> %% 新服限购
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({Aim, ChargeId, Items, LimitNum, Price, BuyPrice, Discount, AimStr}) ->
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            AimArgs = [
                {?holiday_ext_old_price, Price, <<>>}
                ,{?holiday_ext_price, BuyPrice, <<>>}
                ,{?holiday_ext_target, LimitNum, <<>>}
                ,{?holiday_ext_target_val, TargetVal, <<>>}
                ,{?holiday_ext_charge_sale_dis, Discount, <<>>}
                ,{?holiday_ext_charge_id, ChargeId, <<>>}
            ],
            State = util:if_true(TargetVal >= LimitNum, ?holiday_status_after, ?holiday_status_not),
            {Aim, ?l2b(AimStr), State, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, Args, CliReward, RankList};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = RewardT, cli_reward = CliReward, item_effect = ItemEff}, Role = #role{lev = Lev})
    when TBid == ?hd_1051_charge_gift ->
    {BuyLev, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    UseLev = util:if_true(BuyLev == 0, Lev, BuyLev),
    Reward = lists:flatten([RewardTemp || {LevMin, LevMax, RewardTemp} <- RewardT, UseLev >= LevMin andalso UseLev < LevMax]),
    Now = date:unixtime(),
    Fun =
        fun({Aim, ChargeId, Items, LimitNum, Price, BuyPrice, Discount, AimStr}) ->
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            AimArgs = [
                {?holiday_ext_old_price, Price, <<>>}
                ,{?holiday_ext_price, BuyPrice, <<>>}
                ,{?holiday_ext_target, LimitNum, <<>>}
                ,{?holiday_ext_target_val, TargetVal, <<>>}
                ,{?holiday_ext_charge_sale_dis, Discount, <<>>}
                ,{?holiday_ext_charge_id, ChargeId, <<>>}
            ],
            State = util:if_true(TargetVal >= LimitNum, ?holiday_status_after, ?holiday_status_not),
            {Aim, ?l2b(AimStr), State, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, Args, CliReward, RankList};
qry(#holiday{tbid = ?hd_1031_charge_holy_eqm}, _Role) ->  %% 有独立实现方式，这里用于容错提示
    {0, 0, [{0, <<>>, 0, [], []}], [], [], <<>>, []};
qry(#holiday{tbid = ?hd_1032_charge_skin, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    BuyNum = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({_, _, Items, SkinId, ChargeId, OldPrice}) ->
            AimArgs1 = [
                {?holiday_ext_skin, SkinId, <<>>}
                ,{?holiday_ext_charge_id, ChargeId, <<>>}
                ,{?holiday_ext_old_price, OldPrice, <<>>}
            ],
            AimArgs = case lists:keyfind(effects_id, 1, ItemEff) of
                  {_, EffectId} ->
                      [{?holiday_ext_effects_id, EffectId, <<>>} | AimArgs1];
                  _ ->
                      AimArgs1
              end,
            State = util:if_true(BuyNum >= 1, ?holiday_status_after, ?holiday_status_not),
            {0, <<>>, State, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [],
    RankList = [],
    ItemEff2 = lists:keydelete(effects_id, 1, ItemEff),
    {max(0, EndTime - Now), BuyNum, RewardData, ItemEff2, Args, CliReward, RankList};
qry(#holiday{tbid = ?hd_1036_charge_checkin, camp_id = CampId, bid = Bid, start_time = StartTime, end_time = EndTime, reward = [ExtraRate, Reward]}, Role) ->
    Now = date:unixtime(),
    Day = date:day_diff(StartTime, Now) + 1,
    {ShowCount, RealCount, RealDay, IsRedPoint, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),  %% 显示的进度，实际的进度，参与活动的天数，红点，当前领取状态
    IsCharge = var:get_var(Role, day, ?var_day_hd_1036_charge_checkin_charge, 0),
    IsSupply = var:get_var(Role, day, ?var_day_hd_1036_charge_checkin_supply, 0),
    SupplyRealDay = if
                        IsCharge == 0 andalso Day >= RealDay + 2-> RealDay + 2;  %% 若尚未满足条件，则补签天数为实际参与天数的两天后
                        IsCharge == 0 -> 0;
                        IsSupply == 0 andalso Day >= RealDay + 1 -> RealDay + 1;  %% 若已满足当天条件，则为实际的一天后
                        true -> 0
                    end,
    ShowDay = if
                  IsCharge == 0 -> RealDay + 1;
                  IsSupply == 0 -> RealDay;
                  true -> RealDay - 1
              end,
    DayLimitRmb = case lists:keyfind(ShowDay, 1, Reward) of
                      {_, DayLimitRmbT, _, _} -> DayLimitRmbT;
                      _ -> 0
                  end,
    Fun =
        fun({Aim, LimitRmb, ShowL, Items}) ->
                Status = case lists:keyfind(Aim, 1, GetAimList) of
                             false when Aim == SupplyRealDay -> ?holiday_status_erpire;
                             {_, S} -> S;
                             _ -> ?holiday_status_not
                         end,
                NewLimitRmb = util:if_true(Status == ?holiday_status_erpire, util:round(ExtraRate / 1000 * LimitRmb), LimitRmb),
                {ShowId, ShowNum} = case ShowL of
                                        [{ShowIdT, ShowNumT} | _] -> {ShowIdT, ShowNumT};
                                        _ -> {0, 0}
                                    end,
                RestRmb = if
                              IsCharge == ?true andalso Status == ?holiday_status_erpire -> max(0, NewLimitRmb - RealCount);   %% 当天的已激活，则计算剩余是否可补签
                              Status == ?holiday_status_erpire -> max(0, NewLimitRmb + DayLimitRmb - RealCount);  %% 当前的未激活，则计算总的是否可补领
                              IsCharge == ?false andalso Aim == ShowDay -> max(0, NewLimitRmb - RealCount);
                              true -> 0
                          end,
                AimArgs = [{?holiday_ext_target_val, LimitRmb, <<>>}, {?holiday_ext_show_item, ShowId, <<>>}, {?holiday_ext_show_num, ShowNum, <<>>}, {?holiday_ext_rest_rmb, RestRmb, <<>>}],
                {Aim, <<>>, Status, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    {max(0, EndTime - Now), ShowCount, RewardData, [], [{1, ShowDay, <<>>}, {2, IsSupply, <<>>}, {3, IsRedPoint, <<>>}], <<>>, []};
qry(Holiday = #holiday{tbid = TBid}, Role) when TBid =:= ?hd_1037_func_recruit ->
    holiday_rule:qry(Holiday, Role);
qry(Holiday = #holiday{tbid = TBid}, Role) when TBid =:= ?hd_1038_func_recruit_high ->
    holiday_rule:qry(Holiday, Role);
qry(Holiday = #holiday{tbid = TBid}, Role) when TBid =:= ?hd_1041_mergesrv_charge ->
    holiday_rule:qry(Holiday, Role);
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid == ?hd_1042_charge_gift orelse TBid == ?hd_1049_charge_gift -> %% 新服限购
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({Aim, ChargeId, Items, LimitNum, Price, BuyPrice, Discount, Lable, AimStr}) ->
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            AimArgs = [
                {?holiday_ext_old_price, Price, <<>>}
                ,{?holiday_ext_price, BuyPrice, <<>>}
                ,{?holiday_ext_target, LimitNum, <<>>}
                ,{?holiday_ext_target_val, TargetVal, <<>>}
                ,{?holiday_ext_charge_sale_dis, Discount, <<>>}
                ,{?holiday_ext_charge_id, ChargeId, <<>>}
                ,{?holiday_ext_lable, Lable, <<>>}
            ],
            State = util:if_true(TargetVal >= LimitNum, ?holiday_status_after, ?holiday_status_not),
            {Aim, ?l2b(AimStr), State, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, Args, CliReward, RankList};
qry(#holiday{tbid = ?hd_1046_rmb_charge_skin_special, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    BuyNum = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Fun =
        fun({_, _, Items, SkinId, ChargeId, OldPrice}) ->
            AimArgs1 = [
                {?holiday_ext_skin, SkinId, <<>>}
                ,{?holiday_ext_charge_id, ChargeId, <<>>}
                ,{?holiday_ext_old_price, OldPrice, <<>>}
            ],
            AimArgs = case lists:keyfind(effects_id, 1, ItemEff) of
                          {_, EffectId} ->
                              [{?holiday_ext_effects_id, EffectId, <<>>} | AimArgs1];
                          _ ->
                              AimArgs1
                      end,
            State = util:if_true(BuyNum >= 1, ?holiday_status_after, ?holiday_status_not),
            {0, <<>>, State, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    Args = [],
    RankList = [],
    ItemEff2 = lists:keydelete(effects_id, 1, ItemEff),
    {max(0, EndTime - Now), BuyNum, RewardData, ItemEff2, Args, CliReward, RankList};
qry(#holiday{tbid = ?hd_1047_charge_rebate}, _Role) ->  %% 有独立实现方式，这里用于容错提示
    {0, 0, [{0, <<>>, 0, [], []}], [], [], <<>>, []};
qry(#holiday{tbid = ?hd_1050_fire_gift}, _Role) ->  %% 有独立实现方式，这里用于容错提示
    {0, 0, [{0, <<>>, 0, [], []}], [], [], <<>>, []};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [Rewards, _], cli_reward = CliReward, item_effect = ItemEff}, Role)
    when TBid =:= ?hd_1053_new_charge_sale ->
    Now = date:unixtime(),
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    F = fun({Aim, Price, AimRewards, AccLimit, AimStr, OldPrice, Sort}, Acc) ->  %% 这里加了个排序
        {AimStatus, LimitArgs} =
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, _, AccCount} when AccCount =/= 0  ->
                    List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, AccCount, <<>>}, {?holiday_ext_limit_type, 3, <<>>}],
                    {util:if_true(AccCount >= AccLimit, ?holiday_status_after, ?holiday_status_not), List};
                false when Price =:= 0 ->
                    {?holiday_status_act, []};
                false when AccLimit =/= 0 ->
                    List = [{?holiday_ext_limit_num, AccLimit, <<>>}, {?holiday_ext_count, 0, <<>>}, {?holiday_ext_limit_type, 3, <<>>}],
                    {?holiday_status_not, List};
                _ ->
                    {?holiday_status_not, []}
            end,
        AimExt = [{?holiday_ext_sort, Sort, <<>>}, {?holiday_ext_reward_len, 0, <<>>}, {?holiday_ext_old_price, OldPrice, <<>>}, {?holiday_ext_price, Price, <<>>}],
        ItemValList = lists:reverse(format:item_to_val(AimRewards)),
        Data = {Aim, ?l2b(AimStr), AimStatus, ItemValList, AimExt ++ LimitArgs},
        [Data | Acc];
        (Unknow, Acc) ->
            ?ERR("[~ts]活动[Bid:~w]配置有误:~w", [Role#role.name, Bid, Unknow]),
            Acc
        end,
    AimList = lists:foldl(F, [], Rewards),
    {max(0, EndTime - Now), 0, AimList, ItemEff, [], CliReward, []};
qry(#holiday{bid = Bid}, Role) ->
    ?ERR("[~ts]查询未处理的活动[~w]", [Role#role.name, Bid]),
    {error, not_found}.

%% @doc 领取奖励
-spec take(#holiday{}, #role{}, pos_integer(), pos_integer()) -> {error, bitstring()} | {ok, bitstring(), #role{}}.
take(Holiday = #holiday{tbid = ?hd_1003_charge_invest, reward = [{_PackageId, Reward}] }, Role = #role{pid = Pid}, Aim, _Args) ->
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, Items, _AimStr} ->
            case holiday_rule:reward(Holiday, Role, Aim, Items, #{}) of
                Data = {ok, _, #role{}} ->
                    L = [ Aim1 || {Aim1, _, _} <- Reward ],
                    Max = lists:max(L),
                    case Aim =:= Max of
                        true ->
                            role:redirect(Pid, 16601, {}),
                            Data;
                        _ ->
                            Data
                    end;
                Data2 ->
                    Data2
            end;
        _ ->
            {error, ?T("没有对应奖励配置")}
    end;
take(Holiday = #holiday{tbid = ?hd_1004_super_gift, bid = Bid, camp_id = CampId, reward = Reward}, Role, Aim, Args) ->
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:member(Aim, GetAimList) of
        false ->
            case lists:keyfind(Aim, 1, Reward) of
                {_Aim, Conds, Loss, AimRewards, _AimStr} ->
                    case holiday_rule:check_cfg_conds(Role, Holiday, Args, Conds) of
                        ok ->
                            Steps = [gl, take],
                            NewGetAimList = [Aim | GetAimList],
                            Opts = #{aim => Aim, loss => Loss, gain => AimRewards, tv_val => {val, NewGetAimList}},
                            holiday_rule:take_reward(Role, Holiday, Opts, Steps);
                        {false, Msg} -> {error, Msg}
                    end;
                _ ->
                    {error, ?T("未知的超值礼包")}
            end;
        true ->
            {error, ?T("只能购买一次哟")}
    end;
take(Holiday = #holiday{tbid = ?hd_1005_charge_acc, bid = Bid, camp_id = CampId, reward = Reward, start_time = ST}, Role, Aim, _Args) ->
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, Type, _Target, _TargetVal, AimRewards, _AimStr} ->
            Day = date:day_diff(ST, date:unixtime()) + 1,
            {TypeDayList, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            {GetAimList, GainRewards} =
                case Type of %% 1:每日累计充值金额，2：达到累计充值的天数
                    1 ->
                        TmpAimRewards =
                            case lists:keyfind(Day, 1, AimRewards) of
                                {_Day, AimRewardsCfg} -> AimRewardsCfg;
                                _ ->
                                    ?ERR("[~ts][Bid:~w][CampId:~w]活动奖励配置[Day:~w][Aim:~w][Cfg:~w]有误", [Role#role.name, Bid, CampId, Day, Aim, AimRewards]),
                                    []
                            end,
                        case lists:keyfind(Day, 1, TypeDayList) of
                            {Day, DayList} -> {DayList, TmpAimRewards};
                            _ -> {[], TmpAimRewards}
                        end;
                    _ -> {TypeAccList, AimRewards}
                end,
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, Count, ?holiday_status_act} ->
                    Steps = [gl, take],
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, Count, ?holiday_status_after}),
                    {NewTypeDayList, NewTypeAccList} =
                        case Type of
                            1 -> {lists:keystore(Day, 1, TypeDayList, {Day, NewGetAimList}), TypeAccList};
                            _ -> {TypeDayList, NewGetAimList}
                        end,
                    Opts = #{aim => Aim, gain => GainRewards, tv_val => {val, {NewTypeDayList, NewTypeAccList}}},
                    holiday_rule:take_reward(Role, Holiday, Opts, Steps);
                _ ->
                    {error, ?T("未达成领取奖励条件")}
            end;
        _ ->
            {error, ?T("没有可领取的奖励")}
    end;
take(Holiday = #holiday{tbid = ?hd_1007_charge_loss_gold, bid = Bid, camp_id = CampId, reward = Reward }, Role, Aim, _Args) ->
    {LossAccList, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _AssetsId, _AimLoss, AimRewards, _AimStr} ->
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, ?holiday_status_act} ->
                    Steps = [gl, take],
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, ?holiday_status_after}),
                    Opts = #{aim => Aim, gain => AimRewards, tv_val => {val, {LossAccList, NewGetAimList}}},
                    holiday_rule:take_reward(Role, Holiday, Opts, Steps);
                {Aim, ?holiday_status_after} ->
                    {error, ?T("已领取该奖励")};
                _ ->
                    {error, ?T("未达成领取奖励条件")}
            end;
        _ ->
            {error, ?T("没有对应奖励配置")}
    end;
take(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1008_charge_fund, reward = [{_PackageId, Reward}] }, Role = #role{pid = Pid}, Aim, _Args) ->
    {IsActivate, _GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case IsActivate > 0 of
        false ->
            {error, ?T("购买基金后才能领取哦")};
        _ ->
            case lists:keyfind(Aim, 1, Reward) of
                {Aim, Items, _AimStr} ->
                    case holiday_rule:reward(Holiday, Role, Aim, item_lib:merge(Items, []), #{}) of
                        Data = {ok, _, NRole = #role{}} ->
                            case holiday_rule:is_gain_reward(NRole, Holiday) of
                                true -> role:redirect(Pid, 16601, {});
                                _ -> ok
                            end,
                            Data;
                        Data2 ->
                            Data2
                    end;
                _ ->
                    {error, ?T("没有对应奖励配置")}
            end
    end;
take(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1009_charge_back, reward = Reward}, Role = #role{pid = Pid}, Aim, _Args) ->
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, Max, _RmbL, _IdL, Items, _AimStr} ->
            GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, N1, _N2, _OutL} when N1 >= Max ->
                    {error, util:fbin(?T("别点了，每个奖池最多抽~w次哦"), [Max])};
                {Aim, N1, N2, OutL} when N2 > 0 ->
                    CanOutL = [{ItemBid, ItemNum, Rand, IsNotice} || {ItemBid, ItemNum, Rand, CanOutNum, IsNotice, OutMax} <- Items, N1 >= CanOutNum, list_util:keyfind(ItemBid, OutL, 0) < OutMax],
                    {ItemBid, ItemNum, _Rand, IsNotice} = util:rand_list(CanOutL, 3),
                    GL = format:val_to_gain([{ItemBid, ItemNum}], make_holiday),
                    case role_gain:do(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {error, Msg};
                        {ok, Role1} ->
                            case IsNotice of
                                ?true ->
                                    role:apply(async, Pid, {2000, 3000, ?MODULE, apply_broadcast, [#{bid => ?hd_1009_charge_back, push_bid => Bid, item_bid => ItemBid, item_num => ItemNum}]});
                                _ -> pass
                            end,
                            NewOutL = lists:keystore(ItemBid, 1, OutL, {ItemBid, list_util:keyfind(ItemBid, OutL, 0) + 1}),
                            NewGetAimList = lists:keyreplace(Aim, 1, GetAimList, {Aim, N1 + 1, N2 - 1, NewOutL}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, Role1, NewGetAimList, ExpireSec),
                            ?DEBUG("[~ts]领取活动[Bid:~w][CampId:~w]奖励[Aim:~w][timeout:~w]", [Role#role.name, Bid, CampId, Aim, ExpireSec]),
                            holiday:push_bid_can_reward(NewRole, Bid),
                            holiday_ico:push_ico(NewRole, Holiday),
                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_充值返利"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                            sys_conn:pack_send(16610, {Bid, Aim, ItemBid}),
                            {ok, <<>>, NewRole}
                    end;
                _ ->
                    {error, ?T("没有可抽奖次数")}
            end;
        _ ->
            {error, ?T("没有对应奖励配置")}
    end;
take(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = TBid, reward = [{Reward, _Str}], title = Name}, Role, Aim, _Args)
    when TBid == ?hd_1011_charge_login orelse TBid == ?hd_1024_charge_login orelse TBid == ?hd_1025_charge_login orelse TBid == ?hd_1027_charge_login orelse TBid == ?hd_1040_mergesrv_login ->
    {Day, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(Aim, 1, GetAimList) of
        {Aim, ?holiday_status_after} ->
            {error, ?T("该奖励已领取")};
        {Aim, ?holiday_status_not} ->
            {error, ?T("该奖励未激活")};
        {Aim, ?holiday_status_act} ->
            case lists:keyfind(Aim, 1, Reward) of
                {Aim, Items, _AimStr} ->
                    Gain = format:val_to_gain(Items, holiday_partner),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                            NewList = lists:keystore(Aim, 1, GetAimList, {Aim, ?holiday_status_after}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {Day, NewList}, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            holiday:push_bid_can_reward(NewRole, Bid),
                            {ok, <<>>, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {error, Msg}
                    end;
                _ ->
                    {error, ?T("没有对应奖励配置")}
            end;
        _ ->
            {error, ?T("该奖励未激活")}
    end;
take(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1012_charge_charge, reward = Reward}, Role, Aim, _Args) ->
    {DoNumList, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    AwardNum = list_util:keyfind(Aim, GetAimList, 0),
    DoNum = list_util:keyfind(Aim, DoNumList, 0),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _Min, _Max, _Items, _AimStr, _Limit} when AwardNum =< 0 ->
            {error, ?T("该奖励未激活")};
        {Aim, _Min, _Max, _Items, _AimStr, Limit} when DoNum>=Limit ->
            {error, ?T("该奖励全部领取")};
        {Aim, _Min, _Max, Items, _AimStr, _Limit} ->
            Gain = format:val_to_gain(Items, holiday_partner),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_单笔充值"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                    NewList = lists:keystore(Aim, 1, GetAimList, {Aim, AwardNum - 1}),
                    NewDoNumList = lists:keystore(Aim, 1, DoNumList, {Aim, DoNum + 1}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {NewDoNumList, NewList}, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("没有对应奖励配置")}
    end;
take(Holiday = #holiday{tbid = ?hd_1013_charge_acc}, Role, Aim, _Args) ->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = ?hd_1021_accumulate_day}, Role, Aim, _Args) ->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = ?hd_1045_rmb_charge_acc, reward = [DefaultReward, ChannelReward]}, Role = #role{reg_channel = RegChannel, channel = Channel}, Aim, _Args) ->
    Reward = case lists:keyfind(Channel, 1, ChannelReward) of
                 {_, RewardT} when RegChannel == Channel -> RewardT;  %% 有这个平台的特殊奖励
                 _ -> DefaultReward  %% 没有则用默认的
             end,
    NewHoliday = Holiday#holiday{reward = Reward},
    case holiday_rule:take(NewHoliday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = TBid}, Role, Aim, _Args) when TBid =:= ?hd_1022_rmb_charge_acc orelse TBid =:= ?hd_1028_rmb_charge_acc orelse TBid =:= ?hd_1052_rmb_charge_acc orelse TBid =:= ?hd_1054_rmb_charge_acc->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = ?hd_1023_loss_gold}, Role, Aim, _Args) ->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = ?hd_1036_charge_checkin, camp_id = CampId, bid = Bid, reward = [_ExtraRate, Reward]}, Role, Id, _Arg) ->
    {ShowCount, RealCount, RealDay, IsRedPoint, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),  %% 显示的进度，实际的进度，当前领取状态
    case lists:keyfind(Id, 1, GetAimList) of
        {_, ?holiday_status_after} ->
            {error, ?T("该奖励已领取")};
        {_, ?holiday_status_act}  ->  %% 已激活待领取
            case lists:keyfind(Id, 1, Reward) of
                {_, _, _, Items} ->
                    Gain = format:val_to_gain(Items, holiday_charge_checkin),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("运营活动_连充签到"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Id])),
                            NewGetAimList = lists:keystore(Id, 1, GetAimList, {Id, ?holiday_status_after}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {ShowCount, RealCount, RealDay, IsRedPoint, NewGetAimList}, ExpireSec),
                            holiday:push_bid_can_reward(NewRole, Bid),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, <<>>, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {error, Msg}
                    end;
                _ ->
                    {error, ?T("奖励不存在")}
            end;
        _ ->
            {error, ?T("无法领取该奖励")}
    end;
take(Holiday = #holiday{tbid = TBid}, Role, Aim, _Args) when TBid =:= ?hd_1037_func_recruit ->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = TBid}, Role, Aim, _Args) when TBid =:= ?hd_1038_func_recruit_high ->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{tbid = TBid}, Role, Aim, _Args) when TBid =:= ?hd_1041_mergesrv_charge ->
    case holiday_rule:take(Holiday, Role, Aim, #{}) of
        {ok, _Msg, NewRole} -> {ok, <<>>, NewRole};
        {error, Msg} -> {error, Msg};
        Err ->
            ?ERR("[~ts]无法领取奖励:~w", [Role#role.name, Err]),
            {error, <<>>}
    end;
take(Holiday = #holiday{bid = Bid}, Role, Aim, Arg) ->
    ?ERR("[~ts]无法领取奖励[Bid:~w][Aim:~w][Arg:~w][Holiday:~w]", [Role#role.name, Bid, Aim, Arg, Holiday]),
    {error, <<>>}.

%% 公告处理
apply_broadcast(Role, #{bid := ?hd_1009_charge_back, push_bid := Bid, item_bid := ItemBid, item_num := ItemNum}) ->
    Msg = color:msg(?T("快来吸欧气啦，~ts在充值好礼活动中抽到了珍贵的~ts。~ts"), [Role, {item,{ItemBid,ItemNum}}, {href, {?click_type_holiday_charge_back, green, [holiday_lib:get_holiday_type(Bid), Bid], ?T("【我要参与】")}}]),
    notice:broadcast(?say_channel_rumor_left_top, Msg),
    ok;
apply_broadcast(_Role, _) ->
    ok.

%% @doc 充值
-spec fire(#holiday{}, #role{}, tuple()) -> {ok, #role{}}.
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1003_charge_invest, reward = Reward}, Role = #role{name = Name}, #evt_pay{info = Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}}) -> % 投资计划
    case lists:keyfind(PackageId, 1, Reward) of
        {PackageId, RewardList} ->
            {AccVal0, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            case AccVal0 >0 of
                false ->
                    AccVal = 1,
                    Fun =
                        fun(I, L) ->
                            Aim = element(1, I),
                            case lists:keyfind(Aim, 1, GetAimList) of
                                false when AccVal >= Aim -> [{Aim, ?holiday_status_act} | L];
                                false -> L;
                                Temp -> [Temp|L]
                            end
                        end,
                    NewGetAimList = lists:foldl(Fun, [], RewardList),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}, #evt_charge_invest{}],
                    NewRole = role_trigger:fire(Evts, NRole),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    log:save(custom, {NewRole, <<"invest-plan">>, [{msg,util:fbin(?LS("投资计划激活:sn=~ts"), [Sn])}] }),
                    notice:alert(?T("购买成功")),
                    notice:broadcast(rumor_left_top, color:msg(?T("~ts激活了<div fontcolor=#ffb400>超值投资计划</div>，连续7天登录即可领取海量钻石，8倍返钻拿到手软！~ts"), [{role, Name},{href, {?click_type_holiday_buy, green, [Bid], ?T("【我要购买】")}}])),
                    {ok, NewRole};
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("投资充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1005_charge_acc, reward = Reward, start_time = ST}, Role, #evt_pay_acc{gold = Gold}) -> % 累充
    case Gold > 0 of
        true ->
            Day = date:day_diff(ST, date:unixtime()) + 1,
            DayPayAcc = var:get_list_val(Role, day, ?var_day_hd_1005_charge_acc, CampId, 0),
            {TypeDayList, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewDayPayAcc = Gold + DayPayAcc,
            CompFun = fun(Aim, CompVal, Target, TargetVal, Acc) ->
                              AimData = case lists:keyfind(Aim, 1, Acc) of
                                            false -> {Aim, 0, ?holiday_status_not};
                                            TmpAimData -> TmpAimData
                                        end,
                              case AimData of
                                  {Aim, Count, ?holiday_status_not} ->
                                      case CompVal >= Target of
                                          true ->
                                              NewCount = Count + 1,
                                              case NewCount >= TargetVal of
                                                  true -> lists:keystore(Aim, 1, Acc, {Aim, TargetVal, ?holiday_status_act});
                                                  false -> lists:keystore(Aim, 1, Acc, {Aim, NewCount, ?holiday_status_not})
                                              end;
                                          false -> Acc
                                      end;
                                  _ -> Acc
                              end
                      end,
            Fun = fun({Aim, 1, Target, TargetVal, _AimRewards, _AimStr}, {DayList, AccList}) -> %% 1:每日累计充值金额，2：达到累计充值的天数
                          GetL = case lists:keyfind(Day, 1, DayList) of
                                     {Day, GetListVal} -> GetListVal;
                                     _ -> []
                                 end,
                          NewGetL = CompFun(Aim, NewDayPayAcc, Target, TargetVal, GetL),
                          NewDayList = lists:keystore(Day, 1, TypeDayList, {Day, NewGetL}),
                          {NewDayList, AccList};
                     ({Aim, 2, Target, TargetVal, _AimRewards, _AimStr}, {DayList, AccList}) ->
                          case NewDayPayAcc >= Target andalso DayPayAcc < Target of
                              true ->
                                  NewAccList = CompFun(Aim, NewDayPayAcc, Target, TargetVal, AccList),
                                  {DayList, NewAccList};
                              false -> {DayList, AccList}
                          end;
                     (_, Ret) -> Ret
                  end,
            {NewTypeDayList, NewGetAimList} = lists:foldl(Fun, {TypeDayList, TypeAccList}, Reward),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            TvRole = holiday_lib:set_tv_val(CampId, Role, {NewTypeDayList, NewGetAimList}, ExpireSec),
            NewRole = var:set_list_val(TvRole, day, ?var_day_hd_1005_charge_acc, CampId, NewDayPayAcc),
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            {ok, NewRole};
        false ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = TBid, reward = Reward}, Role, #evt_pay{info = Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}})
    when TBid =:= ?hd_1006_charge_sale orelse TBid =:= ?hd_1026_charge_sale orelse TBid =:= ?hd_1035_charge_sale orelse TBid =:= ?hd_1039_mergesrv_sale orelse TBid == ?hd_1048_charge_sale -> % 限时礼包
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(PackageId, 1, Reward) of
        {Aim, _Price, AimRewards, AccLimit, _AimStr, _OldPrice, _Sort} ->  %% 这里加了个排序
            case check_take_tbid_1006(Aim, GetAimList, 0, AccLimit) of
                {ok, DailyCount, AccCount} ->
                    Steps = [gl, buy],
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, DailyCount + 1, AccCount + 1}),
                    Opts = #{aim => PackageId, gain => AimRewards, tv_val => {val, NewGetAimList}, opt => Opt},
                    {ok, NRole, _} = holiday_rule:buy_reward(Role, Holiday, Opts, Steps),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    NewRole = role_trigger:fire(#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, NRole),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, NewRole};
                {error, Err} ->
                    notice:alert(Err),
                    ?DEBUG("[~ts]已激活或领取[Sn:~s][Packageid:~w]", [Role#role.name, Sn, PackageId]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("限时礼包已充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole};
                _Info ->
                    ?ERR("未知错误~w", [_Info]),
                    {ok, Role}
            end;
        {Aim, _Price, AimRewards, AccLimit, _AimStr, _OldPrice} ->
            case check_take_tbid_1006(Aim, GetAimList, 0, AccLimit) of
                {ok, DailyCount, AccCount} ->
                    Steps = [gl, buy],
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, DailyCount + 1, AccCount + 1}),
                    Opts = #{aim => PackageId, gain => AimRewards, tv_val => {val, NewGetAimList}, opt => Opt},
                    {ok, NRole, _} = holiday_rule:buy_reward(Role, Holiday, Opts, Steps),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    NewRole = role_trigger:fire(#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, NRole),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, NewRole};
                {error, Err} ->
                    notice:alert(Err),
                    ?DEBUG("[~ts]已激活或领取[Sn:~s][Packageid:~w]", [Role#role.name, Sn, PackageId]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("限时礼包已充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole};
                _Info ->
                    ?ERR("未知错误~w", [_Info]),
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1007_charge_loss_gold, reward = Reward}, Role, #evt_loss_assets{id = AssetsId, val = Val}) -> % 累计消费
    case Val > 0 of
        true ->
            {TypeLossAccList, TypeGetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            OldLoss = get_loss_tbid_1007(AssetsId, TypeLossAccList),
            NewLossAccList = lists:keystore(AssetsId, 1, TypeLossAccList, {AssetsId, OldLoss + Val}),
            Fun = fun({Aim, AimAssetsId, AimLoss, _AimRewards, _AimStr}, Acc) ->
                        Loss = get_loss_tbid_1007(AimAssetsId, NewLossAccList),
                        AimData = case lists:keyfind(Aim, 1, Acc) of
                                      false -> {Aim, ?holiday_status_not};
                                      TmpAimData -> TmpAimData
                                  end,
                        case AimData of
                            {Aim, ?holiday_status_not} ->
                                case Loss >= AimLoss of
                                    true -> lists:keystore(Aim, 1, Acc, {Aim, ?holiday_status_act});
                                    _ -> Acc
                                end;
                            _ -> Acc
                        end;
                    (_, Ret) -> Ret
                end,
            NewGetAimList = lists:foldl(Fun, TypeGetAimList, Reward),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole = holiday_lib:set_tv_val(CampId, Role, {NewLossAccList, NewGetAimList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            {ok, NewRole};
        false ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1008_charge_fund, reward = Reward}, Role = #role{name = Name, lev = NLev}, #evt_pay{info = Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}}) -> % 成长基金
    case lists:keyfind(PackageId, 1, Reward) of
        {PackageId, RewardList} ->
            {IsActivate0, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            case IsActivate0 > 0 of
                false ->
                    IsActivate = 1,
                    Fun =
                        fun(I, L) ->
                            Aim = element(1, I),
                            case lists:keyfind(Aim, 1, GetAimList) of
                                false when NLev >= Aim -> [{Aim, ?holiday_status_act} | L];
                                false -> L;
                                Temp -> [Temp|L]
                            end
                        end,
                    NewGetAimList = lists:foldl(Fun, [], RewardList),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NRole = holiday_lib:set_tv_val(CampId, Role, {IsActivate, NewGetAimList}, ExpireSec),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}, #evt_charge_fund{}],
                    NewRole = role_trigger:fire(Evts, NRole),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    log:save(custom, {NRole, <<"invest-plan">>, [{msg,util:fbin(?LS("成长基金激活:sn=~ts"), [Sn])}] }),
                    notice:alert(?T("购买成功")),
                    notice:broadcast(rumor_left_top, color:msg(?T("~ts激活了<div fontcolor=#c26706>成长基金</div>，升级即可领取海量钻石，30倍返利伴你成长！~ts"), [{role, Name}, {href, {?click_type_holiday_buy, green, [Bid], ?T("【我要购买】")}}])),
                    {ok, NewRole};
                _ ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("成长基金充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1008_charge_fund, reward = [{_PackageId, Reward}]}, Role = #role{}, #evt_levup{lev = NLev}) -> % 成长基金
    {IsActivate, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    %% 无论是否充值都先激活了
    Fun =
        fun(I, L) ->
            Aim = element(1, I),
            case lists:keyfind(Aim, 1, GetAimList) of
                false when NLev >= Aim -> [{Aim, ?holiday_status_act} | L];
                false -> L;
                Temp -> [Temp|L]
            end
        end,
    NewGetAimList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NRole = holiday_lib:set_tv_val(CampId, Role, {IsActivate, NewGetAimList}, ExpireSec),
    holiday:push_bid_can_reward(NRole, Bid),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1009_charge_back, reward = Reward}, Role = #role{}, #evt_pay{info = #{package_id := PackageId}}) -> % 充值返利
    case [I || I = {_Aim, _Max, _RmbL, IdL, _Items, _AimStr} <- Reward, lists:member(PackageId, IdL)] of
        [{Aim, Max, _RmbL, _IdL, _Items, _AimStr} | _] ->
            GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
            case lists:keyfind(Aim, 1, GetAimList) of
                {Aim, HasNum, CanNum, _OutL} when HasNum + CanNum >= Max ->
                    {ok, Role};
                Ret ->
                    NewGetAimList =
                    case Ret of
                        false -> [{Aim, 0, 1, []} | GetAimList];
                        {Aim, HasNum, CanNum, OutL} -> lists:keyreplace(Aim, 1, GetAimList, {Aim, HasNum, CanNum + 1, OutL})
                    end,
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NRole = holiday_lib:set_tv_val(CampId, Role, NewGetAimList, ExpireSec),
                    holiday:push_bid_can_reward(NRole, Bid),
                    holiday_lib:push_holiday_one(NRole, Bid),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{tbid = TBid, camp_id = CampId, bid = Bid, reward = [{Reward, _}]}, Role = #role{}, Evt)
    when (is_record(Evt, evt_levup) orelse is_record(Evt, evt_zero_push) orelse is_record(Evt, evt_cli_loaded))
    andalso (TBid == ?hd_1011_charge_login orelse TBid == ?hd_1024_charge_login orelse TBid == ?hd_1025_charge_login orelse TBid == ?hd_1027_charge_login orelse TBid == ?hd_1040_mergesrv_login) -> %% 节日登录
    {Day, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Flag = var:get_list_val(Role, day, ?var_day_partner_login, CampId, 0),
    IsExist = lists:keymember(Day + 1, 1, Reward),
    case Flag == 0 of
        false ->
            {ok, Role};
        _ ->
            case lists:keyfind(Day + 1, 1, GetAimList) of
                {_, ?holiday_status_after} ->   %% 修正因bug可以领取多天后的情形
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NRole = holiday_lib:set_tv_val(CampId, Role, {Day + 1, GetAimList}, ExpireSec),
                    NewRole = var:set_list_val(NRole, day, ?var_day_partner_login, CampId, 1),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, NewRole};
                {_, ?holiday_status_act} ->
                    {ok, Role};
                _ when IsExist =:= false ->
                    {ok, Role};
                _ ->
                    NewGetAimList = lists:keystore(Day + 1, 1, GetAimList, {Day + 1, ?holiday_status_act}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NRole = holiday_lib:set_tv_val(CampId, Role, {Day + 1, NewGetAimList}, ExpireSec),
                    NewRole = var:set_list_val(NRole, day, ?var_day_partner_login, CampId, 1),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, NewRole}
            end
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1012_charge_charge, reward = Reward}, Role = #role{}, #evt_pay{info = #{package_id := PackageId, money := Money}}) -> % 单充
    case charge_data:get(PackageId) of
        #charge_data{type = ?charge_type_normal} ->
            case [I || I = {_Aim, Min, Max, _Items, _AimStr, _} <- Reward, Money >= Min andalso Money =< Max] of
                [{Aim, _, _, _, _, Limit} | _] ->
                    {DoNumList, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
                    AwardNum = list_util:keyfind(Aim, GetAimList, 0),
                    DoNum = list_util:keyfind(Aim, DoNumList, 0),
                    case DoNum >= Limit of
                        true -> {ok, Role};
                        _ ->
                            NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, AwardNum + 1}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NRole = holiday_lib:set_tv_val(CampId, Role, {DoNumList, NewGetAimList}, ExpireSec),
                            holiday:push_bid_can_reward(NRole, Bid),
                            holiday_lib:push_holiday_one(NRole, Bid),
                            {ok, NRole}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{bid = Bid, tbid = ?hd_1013_charge_acc}, Role, #evt_pay{gold = Gold}) ->
    {ok, NRole} = holiday_rule:finish_by_acc_val_ge(Gold, Holiday, Role),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1014_charge_sale_star, reward = Reward}, Role, #evt_pay{info = Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}}) -> % 升星直购
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(PackageId, 1, Reward) of
        {PackageId, _OldPrice, _Price, AimRewards, _AimStr} ->
            case lists:member(PackageId, GetAimList) of
                false ->
                    Steps =  [gl, buy],
                    NewGetAimList = [PackageId | GetAimList],
                    Opts = # {aim => PackageId, gain => AimRewards, tv_val => {val, NewGetAimList}, opt =>Opt},
                    {ok, NRole, _} = holiday_rule:buy_reward(Role, Holiday, Opts, Steps),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    NewRole = role_trigger:fire(#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, NRole),
                    {ok, NewRole};
                _ ->
                    ?DEBUG("[~ts]已激活或领取[Sn:~s][Packageid:~w]", [Role#role.name, Sn, PackageId]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("小额直购已充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = TBid, reward = Reward}, Role, #evt_pay{info = Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}})
    when TBid =:= ?hd_1015_charge_sale orelse TBid =:= ?hd_1016_charge_sale orelse TBid =:= ?hd_1017_charge_sale orelse TBid =:= ?hd_1018_charge_sale
    orelse TBid =:= ?hd_1019_charge_sale orelse TBid =:= ?hd_1020_charge_sale -> %% 小额直购
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(PackageId, 1, Reward) of
        {PackageId, _OldPrice, _Price, AimRewards, _AimStr} ->
            case lists:member(PackageId, GetAimList) of
                false ->
                    Steps =  [gl, buy],
                    NewGetAimList = [PackageId | GetAimList],
                    Opts = # {aim => PackageId, gain => AimRewards, tv_val => {val, NewGetAimList}, opt =>Opt},
                    {ok, NRole, _} = holiday_rule:buy_reward(Role, Holiday, Opts, Steps),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    NewRole = role_trigger:fire(#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, NRole),
                    {ok, NewRole};
                _ ->
                    ?DEBUG("[~ts]已激活或领取[Sn:~s][Packageid:~w]", [Role#role.name, Sn, PackageId]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("小额直购已充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_1021_accumulate_day, reward = Reward}, Role, #evt_pay{info = #{money := Money}}) -> % 累充
    case Money > 0 of
        true ->
            {Status, DayPayAcc} = var:get_list_val(Role, day, ?var_day_hd_1021_accumulate_day, CampId, {0, 0}),
            {TypeDay, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            NewTypeDay = TypeDay + 1,
            NewDayPayAcc = Money + DayPayAcc,
            case lists:keyfind(NewTypeDay, 1, Reward) of
                {NewTypeDay, NeedCharge, _, _} when Status == ?false andalso NewDayPayAcc >= NeedCharge ->
                    NewTypeAccList = lists:keystore(NewTypeDay, 1, TypeAccList, {NewTypeDay, ?holiday_status_act}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    TvRole = holiday_lib:set_tv_val(CampId, Role, {NewTypeDay, NewTypeAccList}, ExpireSec),
                    NewRole = var:set_list_val(TvRole, day, ?var_day_hd_1021_accumulate_day, CampId, {?true, NewDayPayAcc}),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        false ->
            {ok, Role}
    end;
fire(Holiday = #holiday{bid = Bid, tbid = ?hd_1045_rmb_charge_acc, reward = [DefaultReward, ChannelReward]}, Role = #role{reg_channel = RegChannel, channel = Channel}, #evt_pay{info = #{money := Money}}) ->
    NewMoney = util:uround(Money),
    Reward = case lists:keyfind(Channel, 1, ChannelReward) of
                 {_, RewardT} when RegChannel == Channel -> RewardT;  %% 有这个平台的特殊奖励
                 _ -> DefaultReward  %% 没有则用默认的
             end,
    NewHoliday = Holiday#holiday{reward = Reward},
    {ok, NRole} = holiday_rule:finish_by_acc_val_ge(NewMoney, NewHoliday, Role),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{bid = Bid, tbid = TBid}, Role, #evt_pay{info = #{money := Money}})
    when TBid =:= ?hd_1022_rmb_charge_acc orelse TBid =:= ?hd_1028_rmb_charge_acc orelse TBid =:= ?hd_1052_rmb_charge_acc orelse TBid =:= ?hd_1054_rmb_charge_acc ->
    NewMoney = util:uround(Money),
    {ok, NRole} = holiday_rule:finish_by_acc_val_ge(NewMoney, Holiday, Role),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{bid = Bid, tbid = ?hd_1023_loss_gold}, Role, #evt_loss_assets{id = AssetsId, val = Val}) -> % 钻石累计消费
    case AssetsId =:= ?assets_gold of
        true ->
            NewVal = util:uround(Val),
            {ok, NRole} = holiday_rule:finish_by_acc_val_ge(NewVal, Holiday, Role),
            holiday_lib:push_holiday_one(NRole, Bid),
            {ok, NRole};
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, tbid = Tbid, bid = Bid, reward = Reward}, Role, #evt_pay{info = Opt = #{package_id := PackageId}}) when Tbid == ?hd_1029_charge_gift ->
    case lists:keyfind(PackageId, 2, Reward) of
        {Aim, _, LimitNum, _BuyPrice, _Price, Items, _AimStr, _GiftTitle} ->
            GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            case TargetVal >= LimitNum of
                true ->
                    ?ERR("[~ts]直购礼包重复购买:~w", [Role#role.name, {CampId, PackageId}]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_新服限购"), util:fbin("运营活动_新服限购超出购买限制，改为充值:package_id=~w", [PackageId])),
                    {ok, NRole};
                _ ->
                    Gain = format:val_to_gain(Items, hd_1029_charge_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole,  ?LS("运营活动_新服限购"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                            NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, TargetVal + 1}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, NewGetAimList, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, tbid = Tbid, bid = Bid, reward = Reward}, Role, #evt_pay{info = Opt = #{package_id := PackageId}})
    when Tbid == ?hd_1030_charge_gift orelse Tbid == ?hd_1033_charge_gift orelse Tbid == ?hd_1034_charge_gift orelse Tbid == ?hd_1043_charge_gift ->
    case lists:keyfind(PackageId, 2, Reward) of
        {Aim, PackageId, Items, LimitNum, _Price, _BuyPrice, _Discount, _AimStr} ->
            GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            case TargetVal >= LimitNum of
                true ->
                    ?ERR("[~ts]51超值礼包重复购买:~w", [Role#role.name, {CampId, PackageId}]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_51神秘礼包"), util:fbin("运营活动_51神秘礼包超出购买限制，改为充值:package_id=~w", [PackageId])),
                    {ok, NRole};
                _ ->
                    Gain = format:val_to_gain(Items, hd_1029_charge_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole,  ?LS("运营活动_51神秘礼包"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                            NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, TargetVal + 1}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, NewGetAimList, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, tbid = Tbid, bid = Bid, reward = RewardT}, Role = #role{lev = Lev}, #evt_pay{info = Opt = #{package_id := PackageId}})
    when Tbid == ?hd_1051_charge_gift ->
    {BuyLev, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    UseLev = util:if_true(BuyLev == 0, Lev, BuyLev),
    Reward = lists:flatten([RewardTemp || {LevMin, LevMax, RewardTemp} <- RewardT, UseLev >= LevMin andalso UseLev < LevMax]),
    case lists:keyfind(PackageId, 2, Reward) of
        {Aim, PackageId, Items, LimitNum, _Price, _BuyPrice, _Discount, _AimStr} ->
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            case TargetVal >= LimitNum of
                true ->
                    ?ERR("[~ts]51超值礼包重复购买:~w", [Role#role.name, {CampId, PackageId}]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_51神秘礼包"), util:fbin("运营活动_51神秘礼包超出购买限制，改为充值:package_id=~w", [PackageId])),
                    {ok, NRole};
                _ ->
                    Gain = format:val_to_gain(Items, hd_1029_charge_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole,  ?LS("运营活动_51神秘礼包"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                            NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, TargetVal + 1}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {UseLev, NewGetAimList}, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, tbid = Tbid, bid = Bid, reward = Reward}, Role, #evt_pay{info = Opt = #{package_id := PackageId}}) when Tbid == ?hd_1032_charge_skin ->
    case lists:keyfind(PackageId, 5, Reward) of
        {_, _, Items, _SkinId, PackageId, _OldPrice} ->
            BuyNum = holiday_lib:get_tv_val(CampId, Bid, Role),
            case BuyNum >= 1 of
                true ->
                    ?ERR("[~ts]运营活动_风王皮肤直购重复购买:~w", [Role#role.name, {CampId, PackageId}]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_风王皮肤直购"), util:fbin("运营活动_风王皮肤直购超出购买限制，改为充值:package_id=~w", [PackageId])),
                    {ok, NRole};
                _ ->
                    Gain = format:val_to_gain(Items, hd_1029_charge_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole,  ?LS("运营活动_风王皮肤直购"), util:fbin("活动:~w:~w", [Bid, CampId])),
                            NewGetAimList = BuyNum + 1,
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, NewGetAimList, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, start_time = StartTime, reward = [ExtraRate, Reward], tbid = ?hd_1036_charge_checkin}, Role, #evt_pay{info = #{money := Money}}) -> % 充值签到
    NewMoney = util:uround(Money),
    case NewMoney > 0 of
        true ->
            Now = date:unixtime(),
            Day = date:day_diff(StartTime, Now) + 1,
            IsCharge = var:get_var(Role, day, ?var_day_hd_1036_charge_checkin_charge, 0),
            IsSupply = var:get_var(Role, day, ?var_day_hd_1036_charge_checkin_supply, 0),
            {ShowCount, RealCount, RealDay, IsRedPoint, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRealCount = RealCount + NewMoney,

            Fun = fun({Aim, LimitRmb, _, _}, {GetAimListT, RealCountT, RealDayT, IsChargeT, IsSupplyT}) ->
                    NewLimitRmb = if
                                      IsChargeT == ?false andalso Aim == (RealDayT + 1) -> LimitRmb;  %% 当天未签到，则按普通标准来
                                      IsChargeT == ?true andalso IsSupplyT == ?false andalso Day >= Aim andalso Aim == (RealDayT + 1) -> util:round(ExtraRate / 1000 * LimitRmb); %% 当前已签到，则补签下一天的
                                      true -> 9999999  %% 其他情况是不可再签到的
                              end,
                    case lists:keyfind(Aim, 1, GetAimListT) of
                        false when RealCountT >= NewLimitRmb -> %% 此时为未激活状态，激活该天奖励
                            NGetAimListT = lists:keystore(Aim, 1, GetAimListT, {Aim, ?holiday_status_act}),
                            NIsChargeT = util:if_true(IsChargeT == ?false, ?true, IsChargeT),  %% 说明此次激活为充值
                            NIsSupplyT = util:if_true(IsChargeT == ?true, ?true, IsSupplyT),   %% 此次激活为补签
                            {NGetAimListT, RealCountT - NewLimitRmb, RealDayT + 1, NIsChargeT, NIsSupplyT};
                        _ -> {GetAimListT, RealCountT, RealDayT, IsChargeT, IsSupplyT}       %% 若原本已经有状态了，则保持原状态
                    end
                end,

            {NewGetAimList, NewRealCount, NewRealDay, NewIsCharge, NewIsSupply} = lists:foldl(Fun, {GetAimList, NRealCount, RealDay, IsCharge, IsSupply}, Reward),

            Role1 = var:set_var(Role, day, ?var_day_hd_1036_charge_checkin_charge, NewIsCharge),
            Role2 = var:set_var(Role1, day, ?var_day_hd_1036_charge_checkin_supply, NewIsSupply),
            NewRole = holiday_lib:set_tv_val(CampId, Role2, {ShowCount + NewMoney, NewRealCount, NewRealDay, IsRedPoint, NewGetAimList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            {ok, NewRole};
        false ->
            {ok, Role}
    end;
fire(Holiday = #holiday{bid = Bid, tbid = TBid}, Role, #evt_high_recruit{count = Times}) when TBid =:= ?hd_1037_func_recruit ->
    {ok, NRole} = holiday_rule:finish_by_acc_val_ge(Times, Holiday, Role),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{bid = Bid, tbid = TBid}, Role, #evt_recruit_high_gift{count = Times}) when TBid =:= ?hd_1038_func_recruit_high ->
    {ok, NRole} = holiday_rule:finish_by_acc_val_ge(Times, Holiday, Role),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{bid = Bid, tbid = TBid}, Role, #evt_pay{info = #{money := Money}}) when TBid =:= ?hd_1041_mergesrv_charge ->
    NewMoney = case Money >= 6 of
                   true ->
                       util:uround(Money);
                   _ ->
                       0
               end,
    {ok, NRole} = holiday_rule:finish_by_acc_val_ge(NewMoney, Holiday, Role),
    holiday_lib:push_holiday_one(NRole, Bid),
    {ok, NRole};
fire(Holiday = #holiday{camp_id = CampId, tbid = Tbid, bid = Bid, reward = Reward}, Role, #evt_pay{info = Opt = #{package_id := PackageId}}) when Tbid == ?hd_1042_charge_gift orelse Tbid == ?hd_1049_charge_gift ->
    case lists:keyfind(PackageId, 2, Reward) of
        {Aim, PackageId, Items, LimitNum, _Price, _BuyPrice, _Discount, _Lable, _AimStr} ->
            GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
            TargetVal = list_util:keyfind(Aim, GetAimList, 0),
            case TargetVal >= LimitNum of
                true ->
                    ?ERR("[~ts]51超值礼包重复购买:~w", [Role#role.name, {CampId, PackageId}]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_51神秘礼包"), util:fbin("运营活动_51神秘礼包超出购买限制，改为充值:package_id=~w", [PackageId])),
                    {ok, NRole};
                _ ->
                    Gain = format:val_to_gain(Items, hd_1042_charge_gift_buy),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole,  ?LS("运营活动_51神秘礼包"), util:fbin("活动:~w:~w:~w", [Bid, CampId, Aim])),
                            NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, TargetVal + 1}),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, NewGetAimList, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, tbid = Tbid, bid = Bid, reward = Reward}, Role, #evt_pay{info = Opt = #{package_id := PackageId}}) when Tbid == ?hd_1046_rmb_charge_skin_special ->
    case lists:keyfind(PackageId, 5, Reward) of
        {_, _, Items, _SkinId, PackageId, _OldPrice} ->
            BuyNum = holiday_lib:get_tv_val(CampId, Bid, Role),
            case BuyNum >= 1 of
                true ->
                    ?ERR("[~ts]运营活动_风王皮肤直购重复购买:~w", [Role#role.name, {CampId, PackageId}]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?LS("运营活动_特殊风王皮肤直购"), util:fbin("运营活动_3-7风王皮肤直购超出购买限制，改为充值:package_id=~w", [PackageId])),
                    {ok, NRole};
                _ ->
                    Gain = format:val_to_gain(Items, hd_1046_rmb_charge_skin_special),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole,  ?LS("运营活动_特殊风王皮肤直购"), util:fbin("活动:~w:~w", [Bid, CampId])),
                            NewGetAimList = BuyNum + 1,
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, NewGetAimList, ExpireSec),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = TBid, reward = [Reward, _]}, Role, #evt_pay{info = Opt = #{sn := Sn, package_id := PackageId, money := Money, currency_type := CurrencyType}})
    when TBid == ?hd_1053_new_charge_sale -> % 限时礼包
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(PackageId, 1, Reward) of
        {Aim, _Price, AimRewards, AccLimit, _AimStr, _OldPrice, _Sort} ->  %% 这里加了个排序
            case check_take_tbid_1006(Aim, GetAimList, 0, AccLimit) of
                {ok, DailyCount, AccCount} ->
                    Steps = [gl, buy],
                    NewGetAimList = lists:keystore(Aim, 1, GetAimList, {Aim, DailyCount + 1, AccCount + 1}),
                    Opts = #{aim => PackageId, gain => AimRewards, tv_val => {val, NewGetAimList}, opt => Opt},
                    {ok, NRole, _} = holiday_rule:buy_reward(Role, Holiday, Opts, Steps),
                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                    NewRole = role_trigger:fire(#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, NRole),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, NewRole};
                {error, Err} ->
                    notice:alert(Err),
                    ?DEBUG("[~ts]已激活或领取[Sn:~s][Packageid:~w]", [Role#role.name, Sn, PackageId]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("限时礼包已充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole};
                _Info ->
                    ?ERR("未知错误~w", [_Info]),
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
fire(Holiday, Role, _Evt) ->
    ?ERR("角色[~ts]处理活动~w失败:~w", [Role#role.name, Holiday, _Evt]),
    {ok, Role}.

%% @doc 零点更新
-spec zero_flush(#role{}, #holiday{}) -> #role{}.
zero_flush(Role = #role{}, Holiday = #holiday{tbid = ?hd_1003_charge_invest, camp_id = CampId, bid = Bid, reward = [{_PackageId, Reward}]}) ->
    {AccVal0, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case AccVal0 > 0 of
        false ->
            Role;
        _ ->
            AccVal = AccVal0 + 1,
            Fun =
                fun(I, L) ->
                    Aim = element(1, I),
                    case lists:keyfind(Aim, 1, GetAimList) of
                        false when AccVal =:= Aim -> [{Aim, ?holiday_status_act} | L];
                        false -> L;
                        Temp -> [Temp|L]
                    end
                end,
            NewGetAimList = lists:foldl(Fun, [], Reward),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            holiday:push_bid_can_reward(NRole, Bid),
            NRole
    end;
zero_flush(Role = #role{id = Rid}, Holiday = #holiday{title = Title, tbid = ?hd_1005_charge_acc, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Rewards, start_time = ST}) ->
    Now = date:unixtime(),
    PassDay = date:day_diff(ST, Now),
    {TypeDayList, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    RewardFun = fun({Day, DayReward}, {Aim, AimRewards, DayList, AccReward}) ->
                    case Day =< PassDay of
                        true ->
                            case lists:keyfind(Aim, 1, DayReward) of
                                {Aim, Count, ?holiday_status_act} ->
                                    NewDayReward = lists:keystore(Aim, 1, DayReward, {Aim, Count, ?holiday_status_after}),
                                    NewDayList = lists:keystore(Day, 1, DayList, {Day, NewDayReward}),
                                    Reward = list_util:keyfind(Day, AimRewards, []),
                                    {Aim, AimRewards, NewDayList, Reward ++ AccReward};
                                _ ->
                                    {Aim, AimRewards, DayList, AccReward}
                            end;
                        _ ->
                            {Aim, AimRewards, DayList, AccReward}
                    end;
            ({AimId, Count, ?holiday_status_act}, {Aim, AimRewards, AccList, AccReward}) ->
                    case Now > EndTime andalso AimId =:= Aim of
                        true ->
                            NewAccList = lists:keystore(AimId, 1, AccList, {AimId, Count, ?holiday_status_after}),
                            {Aim, AimRewards, NewAccList, AimRewards ++ AccReward};
                        _ ->
                            {Aim, AimRewards, AccList, AccReward}
                    end;
            (_, Ret) -> Ret
    end,
    Fun = fun({Aim, 1, _Target, _TargetVal, AimRewards, _AimStr}, {DayList, AccList, RewardList}) -> %% 1:每日累计充值金额，2：达到累计充值的天数
                {_, _, NewDayList, NewRewardList} = lists:foldl(RewardFun, {Aim, AimRewards, DayList, RewardList}, DayList),
                {NewDayList, AccList, NewRewardList};
        ({Aim, 2, _Target, _TargetVal, AimRewards, _AimStr}, {DayList, AccList, RewardList}) ->
            {_, _, NewAccList, NewRewardList} = lists:foldl(RewardFun, {Aim, AimRewards, AccList, RewardList}, AccList),
            {DayList, NewAccList, NewRewardList};
        (_, Ret) -> Ret
     end,
    {NewTypeDayList, NewGetAimList, GetRewards} = lists:foldl(Fun, {TypeDayList, TypeAccList, []}, Rewards),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole = holiday_lib:set_tv_val(CampId, Role, {NewTypeDayList, NewGetAimList}, ExpireSec),
    case GetRewards of
        [] ->
            ok;
        _ ->
            {Assets, Items} = format:split_assets_items(GetRewards),
            Mail = {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("首充连充活动补发")},
            mail:send(Rid, Mail)
    end,
    holiday:push_bid_can_reward(NewRole, Bid),
    holiday_lib:push_holiday_one(NewRole, Bid),
    NewRole;
zero_flush(Role = #role{}, Holiday = #holiday{tbid = TBid, camp_id = CampId, bid = Bid})
    when TBid =:= ?hd_1006_charge_sale orelse TBid =:= ?hd_1026_charge_sale orelse TBid =:= ?hd_1035_charge_sale orelse TBid =:= ?hd_1039_mergesrv_sale
    orelse TBid == ?hd_1048_charge_sale orelse TBid == ?hd_1053_new_charge_sale ->
    GetAimList = holiday_lib:get_tv_val(CampId, Bid, Role),
    NewGetAimList = [ {Aim, 0, AccLimit} || {Aim, _, AccLimit} <- GetAimList ],
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NRole = holiday_lib:set_tv_val(CampId, Role, NewGetAimList, ExpireSec),
    NRole;
zero_flush(Role = #role{id = Rid}, Holiday = #holiday{title = Title, tbid = ?hd_1021_accumulate_day, camp_id = CampId, bid = Bid, reward = Rewards}) ->
    {TypeDay, TypeAccList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun = fun({Aim, _, Award, _}, {Acc1, Acc2}) ->
        case lists:keyfind(Aim, 1, Acc1) of
            {Aim, ?holiday_status_act} ->
                {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
            _ ->
                {Acc1, Acc2}
        end
    end,
    {NewTypeAccList, GetRewards} = lists:foldl(Fun, {TypeAccList, []}, Rewards),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole = holiday_lib:set_tv_val(CampId, Role, {TypeDay, NewTypeAccList}, ExpireSec),
    case GetRewards of
        [] ->
            ok;
        _ ->
            {Assets, Items} = format:split_assets_items(GetRewards),
            Mail = {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("首充连充活动补发")},
            mail:send(Rid, Mail)
    end,
    holiday:push_bid_can_reward(NewRole, Bid),
    holiday_lib:push_holiday_one(NewRole, Bid),
    NewRole;
zero_flush(Role = #role{reg_channel = RegChannel, channel = Channel}, Holiday = #holiday{title = Title, end_time = EndTime, tbid = ?hd_1045_rmb_charge_acc, camp_id = CampId, bid = Bid, reward = [DefaultReward, ChannelReward]}) ->
    {AccVal, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    Rewards = case lists:keyfind(Channel, 1, ChannelReward) of
                 {_, RewardT} when RegChannel == Channel -> RewardT;  %% 有这个平台的特殊奖励
                 _ -> DefaultReward  %% 没有则用默认的
             end,
    case Now >= EndTime of
        false ->
            Role;
        _ ->
            Fun = fun({Aim, Award, _}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
                    _ ->
                        {Acc1, Acc2}
                end
                  end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Rewards),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [] ->
                        NRole;
                    _ ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("累计充值补发"), ?day_s + date:unixtime()}),
                        NewRoleT
                end,
            NewRole
    end;
zero_flush(Role, Holiday = #holiday{title = Title, end_time = EndTime, tbid = TBid, camp_id = CampId, bid = Bid, reward = Rewards})
    when TBid =:= ?hd_1022_rmb_charge_acc orelse TBid =:= ?hd_1028_rmb_charge_acc orelse TBid =:= ?hd_1052_rmb_charge_acc orelse TBid =:= ?hd_1054_rmb_charge_acc ->
    {AccVal, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        false ->
            Role;
        _ ->
            Fun = fun({Aim, Award, _}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
                    _ ->
                        {Acc1, Acc2}
                end
            end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Rewards),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [] ->
                        NRole;
                    _ ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("累计充值补发"), ?day_s + date:unixtime()}),
                        NewRoleT
                end,
            NewRole
    end;
zero_flush(Role, Holiday = #holiday{title = Title, tbid = ?hd_1036_charge_checkin, end_time = EndTime, camp_id = CampId, bid = Bid, reward = [_, Rewards]}) -> % 每日刷新
    Now = date:unixtime(),
    {_ShowCount, _RealCount, RealDay, IsRedPoint, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    case Now >= EndTime of
        false ->
            NewRole = holiday_lib:set_tv_val(CampId, Role, {0, 0, RealDay, IsRedPoint, GetAimList}, ExpireSec),
            holiday_lib:push_holiday_one(NewRole, Bid),
            NewRole;
        _ ->
            Fun = fun({Aim, _, _, Award}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
                    _ ->
                        {Acc1, Acc2}
                end
            end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Rewards),
            NRole = holiday_lib:set_tv_val(CampId, Role, {0, 0, RealDay, IsRedPoint, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [] ->
                        NRole;
                    _ ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("连充签到补发"), ?day_s + date:unixtime()}),
                        NewRoleT
                end,
            NewRole
    end;
zero_flush(Role, Holiday = #holiday{title = Title, end_time = EndTime, tbid = TBid, camp_id = CampId, bid = Bid, reward = Rewards}) when TBid =:= ?hd_1037_func_recruit ->
    {AccVal, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        false ->
            Role;
        _ ->
            Fun = fun({Aim, Award, _}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
                    _ ->
                        {Acc1, Acc2}
                end
                  end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Rewards),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [] ->
                        NRole;
                    _ ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("累计充值补发"), ?day_s + date:unixtime()}),
                        NewRoleT
                end,
            NewRole
    end;
zero_flush(Role, Holiday = #holiday{title = Title, end_time = EndTime, tbid = TBid, camp_id = CampId, bid = Bid, reward = Rewards}) when TBid =:= ?hd_1038_func_recruit_high ->
    {AccVal, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        false ->
            Role;
        _ ->
            Fun = fun({Aim, Award, _}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
                    _ ->
                        {Acc1, Acc2}
                end
                  end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Rewards),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [] ->
                        NRole;
                    _ ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("累计充值补发"), ?day_s + date:unixtime()}),
                        NewRoleT
                end,
            NewRole
    end;
zero_flush(Role, Holiday = #holiday{title = Title, end_time = EndTime, tbid = TBid, camp_id = CampId, bid = Bid, reward = Rewards}) when TBid =:= ?hd_1041_mergesrv_charge ->
    {AccVal, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        false ->
            Role;
        _ ->
            Fun = fun({Aim, Award, _}, {Acc1, Acc2}) ->
                case lists:keyfind(Aim, 1, Acc1) of
                    {Aim, ?holiday_status_act} ->
                        {lists:keyreplace(Aim, 1, Acc1, {Aim, ?holiday_status_after}), Award ++ Acc2};
                    _ ->
                        {Acc1, Acc2}
                end
                  end,
            {NewGetAimList, GetRewards} = lists:foldl(Fun, {GetAimList, []}, Rewards),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {AccVal, NewGetAimList}, ExpireSec),
            NewRole =
                case GetRewards of
                    [] ->
                        NRole;
                    _ ->
                        {Assets, Items} = format:split_assets_items(GetRewards),
                        {ok, NewRoleT} = mail:add(NRole, {util:fbin(?T("~ts奖励补发"), [Title]), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title}]), Assets, Items, ?T("累计充值补发"), ?day_s + date:unixtime()}),
                        NewRoleT
                end,
            NewRole
    end;
zero_flush(Role, _Holiday) ->
    Role.

%% @doc 货币直接购买活动奖励（直购）接口
-spec buy(#role{}, Opts :: map()) -> {ok, #role{}, NewOpts :: map()}.
buy(Role, Opts = #{package_id := PackageId, data_mod := DataMod}) ->
    case DataMod:get(PackageId) of
        #charge_data{type = ?charge_type_buy} ->
            Bids = [],
            buy(Role, Opts, Bids);
        _ ->
            {ok, Role, Opts}
    end;
buy(Role, Opts) -> {ok, Role, Opts}.

buy(Role, Opt, []) -> {ok, Role, Opt};
buy(Role, Opt, [Bid | Rest]) ->
    case holiday_lib:get_open_holiday(Bid) of
        Holiday = #holiday{} ->
            {ok, NewRole, NewOpt} = buy(Role, Opt, Holiday),
            buy(NewRole, NewOpt, Rest);
        _ ->
            buy(Role, Opt, Rest)
    end;
buy(Role, Opt, #holiday{bid = Bid}) ->
    ?ERR("[~ts]未处理的货币直接购买的奖励[Bid:~w][Args:~w]", [Role#role.name, Bid, Opt]),
    {ok, Role, Opt}.

%% @doc 检查活动tbid = ?hd_1006_charge_sale的购买条件
check_take_tbid_1006(Aim, GetAimList, DailyLimit, AccLimit) ->
    case lists:keyfind(Aim, 1, GetAimList) of
        {Aim, DailyCount, AccCount} when  (DailyLimit =:= 0 andalso AccLimit =:= 0)
            orelse (DailyLimit =/= 0 andalso DailyCount < DailyLimit)
            orelse (AccLimit =/= 0 andalso AccCount < AccLimit)->
            {ok, DailyCount, AccCount};
        false ->
            {ok, 0, 0};
        {_Aim, _, _} ->
            {error, ?T("已达到购买次数限制，无法继续购买")};
        _ ->
            {error, ?T("没有对应奖励配置")}
    end.

get_loss_tbid_1007(AssetsId, LossAccList) ->
    case item_data:assets_code2atom(AssetsId) of
        red_gold_or_gold ->
            do_get_loss_tbid_1007(item_data:assets_atom2code(gold), LossAccList) + do_get_loss_tbid_1007(item_data:assets_atom2code(red_gold), LossAccList);
        _ ->
            do_get_loss_tbid_1007(AssetsId, LossAccList)
    end.

do_get_loss_tbid_1007(AssetsId, GetAimList) ->
    case lists:keyfind(AssetsId, 1, GetAimList) of
        {_, Val} -> Val;
        _ -> 0
    end.
