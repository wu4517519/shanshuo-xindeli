%%----------------------------------------------------
% 功能类活动
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule_func).
-export([
    get_exchange_info/2
    ,fire/3
    ,qry/2
    ,take/4
    ,zero_flush/2
    ,send_mail/2
    ,set_timer/1
]).
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("dungeon.hrl").
-include("gain.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("assets.hrl").
-include("mail.hrl").
-include("item.hrl").
-include("condition.hrl").
-include("var.hrl").
-include("exchange.hrl").

%% @doc 获取商城数据
-spec get_exchange_info(#holiday{}, #role{}) -> list().
get_exchange_info(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [_, _, ExchangeName, NeedId, Reward]}, Role)
    when TBid =:= ?hd_3003_func_drop orelse TBid =:= ?hd_3010_func_drop orelse TBid =:= ?hd_3011_func_drop orelse TBid =:= ?hd_3012_func_drop
    orelse TBid =:= ?hd_3017_func_drop ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, BStr}, Acc) ->
            Num = list_util:keyfind(Aim, Lists, 0),
            [{Aim, BStr, Num, LimitNum, IsLable, ExpendId, ExpendNum, Award, []}|Acc]
        end,
    ExchangeList = lists:foldl(Fun, [], Reward),
    [{Bid, EndTime, ExchangeName, NeedId, ExchangeList}];
get_exchange_info(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [ExchangeName, Reward]}, Role)
    when TBid =:= ?hd_3018_func_lantern_adventure ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    Fun =
        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, LimitDay, BStr}, Acc) ->
            case DoDay >= LimitDay of
                true ->
                    Num = list_util:keyfind(Aim, Lists, 0),
                    [{Aim, BStr, Num, LimitNum, IsLable, ExpendId, ExpendNum, Award, []}|Acc];
                _ ->
                    Acc
            end
        end,
    ExchangeList = lists:foldl(Fun, [], Reward),
    [{Bid, EndTime, ExchangeName, 0, ExchangeList}];
get_exchange_info(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [ExchangeName, Reward]}, Role)
    when TBid =:= ?hd_3031_func_lantern_adventure ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure1'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    Fun =
        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, LimitDay, BStr}, Acc) ->
            case DoDay >= LimitDay of
                true ->
                    Num = list_util:keyfind(Aim, Lists, 0),
                    [{Aim, BStr, Num, LimitNum, IsLable, ExpendId, ExpendNum, Award, []}|Acc];
                _ ->
                    Acc
            end
        end,
    ExchangeList = lists:foldl(Fun, [], Reward),
    [{Bid, EndTime, ExchangeName, 0, ExchangeList}];
get_exchange_info(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [ExchangeName, Reward]}, Role)
    when TBid =:= ?hd_3032_func_lantern_adventure ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure2'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    Fun =
        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, LimitDay, BStr}, Acc) ->
            case DoDay >= LimitDay of
                true ->
                    Num = list_util:keyfind(Aim, Lists, 0),
                    [{Aim, BStr, Num, LimitNum, IsLable, ExpendId, ExpendNum, Award, []}|Acc];
                _ ->
                    Acc
            end
        end,
    ExchangeList = lists:foldl(Fun, [], Reward),
    [{Bid, EndTime, ExchangeName, 0, ExchangeList}];
get_exchange_info(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [ExchangeName, Reward]}, Role)
    when TBid =:= ?hd_3033_func_lantern_adventure ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure3'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    Fun =
        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, LimitDay, BStr}, Acc) ->
            case DoDay >= LimitDay of
                true ->
                    Num = list_util:keyfind(Aim, Lists, 0),
                    [{Aim, BStr, Num, LimitNum, IsLable, ExpendId, ExpendNum, Award, []}|Acc];
                _ ->
                    Acc
            end
        end,
    ExchangeList = lists:foldl(Fun, [], Reward),
    [{Bid, EndTime, ExchangeName, 0, ExchangeList}];
get_exchange_info(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [ExchangeName, NeedId, Reward]}, Role)
    when TBid =:= ?hd_3029_snatch orelse TBid =:= ?hd_3037_func_petard orelse TBid =:= ?hd_3049_func_valentines ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, BStr}, Acc) ->
            Num = list_util:keyfind(Aim, Lists, 0),
            [{Aim, BStr, Num, LimitNum, IsLable, ExpendId, ExpendNum, Award, []}|Acc]
        end,
    ExchangeList = lists:foldl(Fun, [], Reward),
    [{Bid, EndTime, ExchangeName, NeedId, ExchangeList}];
get_exchange_info(Holiday = #holiday{tbid = ?hd_3040_monopoly, bid = Bid, end_time = EndTime}, Role) ->
    ExchangeList = exchange:get_holiday_exchange(Holiday, Role),
    ExchangeName = ?T("圣夜商店"),
    NeedId = 80244,
    [{Bid, EndTime, ExchangeName, NeedId, ExchangeList}];
get_exchange_info(_Holiday, _Role) ->
    ?DEBUG("请求了未处理的商城数据~w", [_Holiday]),
    [].

%% @doc 事件触发处理
-spec fire(#holiday{}, #role{}, tuple()) -> {ok, #role{}}.
fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_3007_func_honor, reward = [{AllAward, Reward}]}, Role = #role{assets = #assets{vip_exp = VipExp}}, #evt_cli_loaded{}) -> % 称号礼活动在登录是判断任务是否激活
    {AllAwardStaus, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, {Evt, Type}, _BStr, _Award}, Acc) ->
            case list_util:keyfind(Aim, Lists, 0) of
                Status = ?holiday_status_not ->
                    NewStatus =
                        case Evt of
                            evt_month_card ->
                                case month_card:is_activate(Role, Type) of
                                    true -> ?holiday_status_act;
                                    _ -> Status
                                end;
                            evt_charge_invest ->
                                case holiday_lib:get_tv_val(1001, ?hd_991003_charge_invest, Role) of
                                    {AccVal0, _} when AccVal0 > 0 -> ?holiday_status_act;
                                    _ -> Status
                                end;
                            evt_charge_fund ->
                                case holiday_lib:get_tv_val(1001, ?hd_991003_charge_invest, Role) of
                                    {AccVal0, _} when AccVal0 > 0 -> ?holiday_status_act;
                                    _ -> Status
                                end;
                            evt_pay ->
                                case VipExp > 0 of
                                    true -> ?holiday_status_act;
                                    _ -> Status
                                end;
                            _ -> Status
                        end,
                    [{Aim, NewStatus} | Acc];
                Status ->
                    [{Aim, Status} | Acc]
            end
        end,
    NewList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    {NewRole, NewAllAwardStaus} = do_mail(Role, NewList, AllAward, AllAwardStaus),
    NewRole2 = holiday_lib:set_tv_val(CampId, NewRole, {NewAllAwardStaus, NewList}, ExpireSec),
    holiday:push_bid_can_reward(NewRole2, Bid),
    holiday_lib:push_holiday_one(NewRole2, Bid),
    {ok, NewRole2};
fire(Holiday = #holiday{tbid = ?hd_3007_func_honor}, Role = #role{}, #evt_pay{}) -> % 充值
    do_func_honor_fire(Holiday, Role, evt_pay, 0);
fire(Holiday = #holiday{tbid = ?hd_3007_func_honor}, Role = #role{}, #evt_charge_invest{}) -> % 投资计划激活
    do_func_honor_fire(Holiday, Role, evt_charge_invest, 0);
fire(Holiday = #holiday{tbid = ?hd_3007_func_honor}, Role = #role{}, #evt_charge_fund{}) -> % 成长基金激活
    do_func_honor_fire(Holiday, Role, evt_charge_fund, 0);
fire(Holiday = #holiday{tbid = ?hd_3007_func_honor}, Role = #role{}, #evt_month_card{type = Type}) -> % 月卡激活
    do_func_honor_fire(Holiday, Role, evt_month_card, Type);

fire(Holiday = #holiday{tbid = TBid, camp_id = CampId, bid = Bid, reward = Reward}, Role = #role{}, #evt_partner_star_up{star = Star}) when TBid == ?hd_3013_func_star_up1 orelse TBid == ?hd_3014_func_star_up2 -> % 英雄升星触发
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, MaxCount, NeedStart, _Award, _BStr}, Acc) ->
            {FinishCount, AwardCount} = list_util:keyfind(Aim, Lists, {0, 0}),
            case Star == NeedStart of
                true ->
                    case FinishCount >= MaxCount of
                        true ->
                            [{Aim, {FinishCount, AwardCount}} | Acc];
                        _ ->
                            [{Aim, {FinishCount + 1, AwardCount}} | Acc]
                    end;
                _ ->
                    [{Aim, {FinishCount, AwardCount}} | Acc]
            end
        end,
    NewList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole2 = holiday_lib:set_tv_val(CampId, Role, NewList, ExpireSec),
    holiday:push_bid_can_reward(NewRole2, Bid),
    holiday_lib:push_holiday_one(NewRole2, Bid),
    {ok, NewRole2};

fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_3023_func_login_activity}, Role, #evt_gain_activity{val = Val}) -> % 登陆活跃
    case Val > 0 of
        true ->
            {Count, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NewRole = holiday_lib:set_tv_val(CampId, Role, {Count + Val, GetAimList}, ExpireSec),
            holiday:push_bid_can_reward(NewRole, Bid),
            holiday_lib:push_holiday_one(NewRole, Bid),
            {ok, NewRole};
        false ->
            {ok, Role}
    end;

fire(Holiday = #holiday{camp_id = CampId, bid = Bid, tbid = ?hd_3025_func_break_egg, reward = Reward}, Role, #evt_holiday_break_egg{count = AddCount}) ->
    {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    NewCount = Count + AddCount,
    Fun =
        fun({Aim, NeedCount, _Award, _BStr}, Acc) ->
            case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
                ?holiday_status_not when NeedCount =< NewCount ->
                    [{Aim, ?holiday_status_act} | Acc];
                Status ->
                    [{Aim, Status} | Acc]
            end
        end,
    NewList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole2 = holiday_lib:set_tv_val(CampId, Role, {NewCount, NewList}, ExpireSec),
    holiday:push_bid_can_reward(NewRole2, Bid),
    holiday_lib:push_holiday_one(NewRole2, Bid),
    {ok, NewRole2};

fire(Holiday = #holiday{tbid = ?hd_3026_func_star_up_specific, camp_id = CampId, bid = Bid, reward = Reward}, Role = #role{}, Evt)
    when is_record(Evt, evt_partner_star_up) orelse is_record(Evt, evt_partner_star_up_specific) -> % 觉醒升星触发
    {PBid, Star} = case Evt of
                       #evt_partner_star_up{bid = PBidT, star = StarT} -> {PBidT, StarT};
                       #evt_partner_star_up_specific{bid = PBidT, star = StarT} -> {PBidT, StarT};
                       _ -> {0, 0}
                   end,
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, MaxCount, NeedPartnerBid, NeedStart, _Award, _BStr}, Acc) ->
            {FinishCount, AwardCount} = list_util:keyfind(Aim, Lists, {0, 0}),
            case NeedPartnerBid == PBid andalso Star >= NeedStart of
                true ->
                    case FinishCount >= MaxCount of
                        true ->
                            [{Aim, {FinishCount, AwardCount}} | Acc];
                        _ ->
                            [{Aim, {FinishCount + 1, AwardCount}} | Acc]
                    end;
                _ ->
                    [{Aim, {FinishCount, AwardCount}} | Acc]
            end
        end,
    NewList = lists:foldl(Fun, [], Reward),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole2 = holiday_lib:set_tv_val(CampId, Role, NewList, ExpireSec),
    holiday:push_bid_can_reward(NewRole2, Bid),
    holiday_lib:push_holiday_one(NewRole2, Bid),
    {ok, NewRole2};

fire(Holiday = #holiday{tbid = ?hd_3028_exchange, camp_id = CampId, bid = Bid}, Role = #role{}, #evt_zero_push{}) -> % 觉醒升星触发
    {_DayList, BuyList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole2 = holiday_lib:set_tv_val(CampId, Role, {[], BuyList}, ExpireSec),
    holiday_lib:push_holiday_one(NewRole2, Bid),
    {ok, NewRole2};

fire(Holiday, Role, _Evt) ->
    ?ERR("角色[~ts]处理活动~w失败:~w", [Role#role.name, Holiday, _Evt]),
    {ok, Role}.

do_func_honor_fire(Holiday = #holiday{camp_id = CampId, bid = Bid, reward = [{AllAward, Reward}]}, Role, Atom, Type) ->
    case [I || I = {_Aim, {Evt, TypeT}, _, _Award} <- Reward, Evt == Atom andalso TypeT == Type] of
        [{Aim, _, _, _} | _] ->
            {AllAwardStaus, GetAimList} =
                case holiday_lib:get_tv_val(CampId, Bid, Role) of
                    {0, []} ->
                        {0, [{IdT, ?holiday_status_not}||{IdT, _, _, _}<-Reward]};
                    Val -> Val
                end,
            case lists:keyfind(Aim, 1, GetAimList) of
                {_, Status} when Status =/= ?holiday_status_not ->
                    {ok, Role};
                _ ->
                    NewList = lists:keystore(Aim, 1, GetAimList, {Aim, ?holiday_status_act}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    {NewRole, NewAllAwardStaus} = do_mail(Role, NewList, AllAward, AllAwardStaus),
                    NewRole2 = holiday_lib:set_tv_val(CampId, NewRole, {NewAllAwardStaus, NewList}, ExpireSec),
                    holiday:push_bid_can_reward(NewRole2, Bid),
                    holiday_lib:push_holiday_one(NewRole2, Bid),
                    {ok, NewRole2}
            end;
        _ ->
            {ok, Role}
    end.
do_mail(Role, NewList, AllAward, OldStatus) ->
    case [AimT||{AimT, StatusT}<-NewList, StatusT == ?holiday_status_not] == [] andalso OldStatus == 0 of
        true ->
            Content = ?T("恭喜您达成所有条件,获得了尊贵的称号礼"),
            {MailAssets, MailItems} = format:split_assets_items(AllAward),
            Mail = {?T("强力称号礼奖励"), Content, MailAssets, MailItems, ?T("强力称号礼奖励")},
            {ok, NewRoleT} = mail:add(Role, Mail),
            {NewRoleT, 1};
        _ ->
            {Role, OldStatus}
    end.

%% @doc 查询活动数据
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().
qry(#holiday{tbid = ?hd_3002_lev_gift}, _Role) ->  %% 有独立实现方式，这里用于容错提示
    {0, 0, [], [], [], <<>>, []};
qry(#holiday{tbid = ?hd_3003_func_drop, reward = [_, _, _, NeedId, _], end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, _Role) ->
    Now = date:unixtime(),
%%    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
%%    Fun =
%%        fun({Aim, LimitNum, ExpendId, ExpendNum, Award, IsLable, BStr}) ->
%%            Num = list_util:keyfind(Aim, Lists, 0),
%%            AimArgs = [
%%                {?holiday_ext_target, LimitNum, <<>>}
%%                ,{?holiday_ext_target_val, Num, <<>>}
%%                ,{?holiday_ext_expend_id, ExpendId, <<>>}
%%                ,{?holiday_ext_expend_num, ExpendNum, <<>>}
%%                ,{?holiday_ext_lable, IsLable, <<>>}
%%            ],
%%            {Aim, BStr, 0, Award, AimArgs};
%%            (I) ->
%%                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
%%                {0, <<>>, 0, [], []}
%%        end,
%%    RewardData = [Fun(I) || I <- Reward],
    RewardData = [{0, <<>>, 0, [], [{?holiday_ext_target, NeedId, <<>>}]}],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_3006_func_partner, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({PartnerBid, Aim, ExpendId, ExpendNum, Award, {ShowId, ShowNum}}) ->
            Num = list_util:keyfind(PartnerBid, Lists, 0),
            Status =
                if
                    Num >= Aim -> ?holiday_status_after;
                    true -> ?holiday_status_not
                end,
            AimArgs = [
                {?holiday_ext_partner_bid, PartnerBid, <<>>}
                ,{?holiday_ext_partner_item_bid, ExpendId, <<>>}
                ,{?holiday_ext_partner_item_num, ExpendNum, <<>>}
                ,{?holiday_ext_partner_item2_bid, ShowId, <<>>}
                ,{?holiday_ext_partner_item2_num, ShowNum, <<>>}
            ],
            {Aim, <<>>, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_3007_func_honor, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [{_, Reward}], cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    {AllAwardStaus, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, {Evt, _}, BStr, Award}) ->
            Status = list_util:keyfind(Aim, Lists, 0),
            GotoType =
            case Evt of
                evt_month_card -> ?holiday_ext_cli_goto_month_card;
                evt_charge_invest -> ?holiday_ext_cli_goto_charge_invest;
                evt_charge_fund -> ?holiday_ext_cli_goto_charge_fund;
                _ -> ?holiday_ext_cli_goto_chage
            end,
            AimArgs = [
                {?holiday_ext_cli_goto, GotoType, <<>>}
            ],
            {Aim, BStr, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), AllAwardStaus, RewardData, ItemEff, [], CliReward, RankList};
qry(Holiday = #holiday{tbid = ?hd_3009_func_groupon, bid = Bid, camp_id = CampId, end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    {Status, _} = holiday_lib:get_tv_val(CampId, Bid, Role),
    {AccRebate, AimList} = holiday_groupon:reward_info(Holiday, Role),
    NewStatus = util:if_true(AccRebate > 0, Status, 1),
    Args = [{?holiday_int_args_status, NewStatus, <<>>}, {?holiday_int_args_camp_id, CampId, <<>>}],
    {max(0, EndTime - Now), AccRebate, AimList, ItemEff, Args, CliReward, []};
qry(#holiday{tbid = TBid, reward = [_, _, _, NeedId, _], end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, _Role)
    when TBid =:= ?hd_3010_func_drop orelse TBid =:= ?hd_3011_func_drop orelse TBid =:= ?hd_3012_func_drop orelse TBid =:= ?hd_3017_func_drop->
    %% 新增掉落活动注意要在holiday_mgr:check_open/1里面加上
    Now = date:unixtime(),
    RewardData = [{0, <<>>, 0, [], [{?holiday_ext_target, NeedId, <<>>}]}],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = TBid, camp_id = CampId, bid = Bid, reward = Reward, end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, Role) when TBid == ?hd_3013_func_star_up1 orelse TBid == ?hd_3014_func_star_up2 ->
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, MaxCount, _NeedStart, Award, BStr}) ->
            {FinishCount, AwardCount} = list_util:keyfind(Aim, Lists, {0, 0}),
            Status = util:if_true(FinishCount > AwardCount, ?true, ?false),
            AimArgs = [
                {?holiday_ext_target, MaxCount, <<>>},
                {?holiday_ext_count, FinishCount, <<>>}
            ],
            {Aim, BStr, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_3015_func_lantern_festival, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3016_func_make, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3018_func_lantern_adventure, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3031_func_lantern_adventure, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3032_func_lantern_adventure, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3033_func_lantern_adventure, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3019_func_recruit, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3020_func_work_start, camp_id = CampId, bid = Bid, start_time = StartTime, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role = #role{reg_time = RegTime}) ->
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Days = date:diff(day, Now, StartTime) + 1,
    Time_4_5 = 1585929600 + 86400,
    Fun =
        fun({Aim, Award, AimStr}) ->
                Status = 
                case lists:keyfind(Aim, 1, Lists) of 
                    {Aim, Status0} -> Status0;
                    _ when CampId =:= 49994 andalso Aim =:= 1 andalso RegTime < Time_4_5 -> ?holiday_status_act;
                    _ when Days > Aim -> ?holiday_status_erpire;
                    _ when Days =:= Aim -> ?holiday_status_act;
                    _ -> ?holiday_status_not 
                end,
                AimArgs = [],
                {Aim, AimStr, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [{1,StartTime,<<>>},{2,EndTime,<<>>}], CliReward, RankList};
qry(#holiday{tbid = ?hd_3021_func_full_reduction, camp_id = CampId, bid = Bid, start_time = StartTime, end_time = EndTime, reward = Reward}, Role) ->
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, Name, ItemId, ItemNum, Price, LimitCount, LimitType}) ->
            TarVal = list_util:keyfind(Aim, Lists, 0),
            AimArgs = [
                {?holiday_ext_limit_num, LimitCount, <<>>},
                {?holiday_ext_count, TarVal, <<>>},
                {?holiday_ext_price, Price, <<>>},
                {?holiday_ext_limit_type, LimitType, <<>>}
            ],
            {Aim, Name, 0, [{ItemId, ItemNum}], AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    {max(0, EndTime - Now), 0, RewardData, [], [{1,StartTime,<<>>},{2,EndTime,<<>>}], <<>>, []};
qry(#holiday{tbid = ?hd_3022_func_dial, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3023_func_login_activity, camp_id = CampId, bid = Bid, start_time = StartTime, end_time = EndTime, reward = [LossGold, AddCount, Reward, BuyLists]}, Role) ->
    Now = date:unixtime(),
    Day = date:day_diff(StartTime, Now) + 1,
    {Count, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, LimitCount, Items}) ->
                Status = case lists:member(Aim, GetAimList) of
                             true -> ?holiday_status_after;
                             _ -> util:if_true(Count >= LimitCount, ?holiday_status_act, ?holiday_status_not)
                         end,
                AimArgs = [{?holiday_ext_limit_num, LimitCount, <<>>}],
                {Aim, <<>>, Status, Items, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    BuyLimit = list_util:keyfind(Day, BuyLists, 0),
    BuyCount = var:get_var(Role, day, ?var_day_holiday_login_activity_buy, 0),
    {max(0, EndTime - Now), Count, RewardData, [], [{1,StartTime,<<>>},{2,EndTime,<<>>}, {3,BuyLimit,<<>>}, {4,BuyCount,<<>>}, {5,LossGold,<<>>}, {6,AddCount,<<>>}], <<>>, []};
qry(#holiday{tbid = ?hd_3024_func_break_egg, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3025_func_break_egg, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, NeedCount, Award, BStr}) ->
                Status = list_util:keyfind(Aim, Lists, 0),
                AimArgs = [
                    {?holiday_ext_target, NeedCount, <<>>}
                    ,{?holiday_ext_target_val, Count, <<>>}
                ],
                {Aim, BStr, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), Count, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_3026_func_star_up_specific, camp_id = CampId, bid = Bid, reward = Reward, end_time = EndTime, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun =
        fun({Aim, MaxCount, NeedPartnerBid, _NeedStart, Award, BStr}) ->
                {FinishCount, AwardCount} = list_util:keyfind(Aim, Lists, {0, 0}),
                Status = if
                             FinishCount > AwardCount -> ?holiday_status_act;
                             MaxCount > AwardCount -> ?holiday_status_not;
                             true -> ?holiday_status_after
                         end,
                AimArgs = [
                    {?holiday_ext_target, MaxCount, <<>>},
                    {?holiday_ext_count, FinishCount, <<>>},
                    {?holiday_ext_partner_bid, NeedPartnerBid, <<>>}
                ],
                {Aim, BStr, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{tbid = ?hd_3027_func_partner_convert, camp_id = CampId, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    Args = [{?holiday_int_args_camp_id, CampId, <<>>}],
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], Args, <<>>, []};
qry(#holiday{tbid = ?hd_3028_exchange, camp_id = CampId, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    Args = [{?holiday_int_args_camp_id, CampId, <<>>}],
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], Args, <<>>, []};
qry(#holiday{tbid = ?hd_3029_snatch, camp_id = CampId, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    Args = [{?holiday_int_args_camp_id, CampId, <<>>}],
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], Args, <<>>, []};
qry(#holiday{tbid = ?hd_3030_partner_rebirth, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [], <<>>, []};
qry(#holiday{tbid = ?hd_3034_func_recruit_elite, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3036_func_skin_draw}, _Role) ->  %% 有独立实现方式，这里用于容错提示
    {error, not_found};
qry(#holiday{tbid = ?hd_3038_advance, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) ->   %% 该活动只配置一个奖励，所以ID固定为0
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    RewardData = case lists:keyfind(0, 1, Lists) of
                     false ->
                         [{0, <<>>, ?holiday_status_act, Reward, []}];
                     _ ->
                         [{0, <<>>, ?holiday_status_after, Reward, []}]
                 end,
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, []};
qry(#holiday{tbid = ?hd_3040_monopoly}, _Role) ->  %% 有独立实现方式，这里用于容错提示
    {error, not_found};
qry(#holiday{tbid = ?hd_3041_func_sprite_lottery, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3042_func_return_exchange, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3043_func_carnival, camp_id = CampId, bid = Bid, end_time = EndTime, reward = [_, Reward], cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    {_, AwardId} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                       {IsPointT, AwardIdT} -> {IsPointT, AwardIdT};
                       {IsPointT, AwardIdT, _} -> {IsPointT, AwardIdT};
                       Temp -> Temp
                   end,
    Fun =
        fun({Aim, Award}) ->
            Status = util:if_true(Aim =< AwardId, ?holiday_status_after, ?holiday_status_act),
            AimArgs = [],
            {Aim, <<>>, Status, Award, AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    {max(0, EndTime - Now), 0, RewardData, ItemEff, [], CliReward, []};
qry(#holiday{tbid = ?hd_3044_func_sprite_decompound, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3045_func_optional_lottery, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3046_func_holiday_dog, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3047_func_time_award, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3048_func_h5_year, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3050_func_valentine_boss, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3051_func_recruit_lucky, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [{0, <<>>, 0, [], []}], [], [],<<>>, []};
qry(#holiday{tbid = ?hd_3053_func_practise_tower, end_time = EndTime}, _Role) ->
    Now = date:unixtime(),
    {max(0, EndTime - Now), 0, [], [], [],<<>>, []};
qry(#holiday{bid = Bid}, Role) ->
    ?ERR("[~ts]查询未处理的活动[Bid:~w]", [Role#role.name, Bid]),
    {error, not_found}.

%% @doc 领取奖励
-spec take(#holiday{}, #role{}, pos_integer(), pos_integer()) -> {error, bitstring()} | {ok, bitstring(), #role{}}.
take(Holiday = #holiday{title = Name, tbid = TBid, camp_id = CampId, bid = Bid, reward = [_, _, _, _, Reward]}, Role, Aim, BuyNum)
    when TBid =:= ?hd_3003_func_drop orelse TBid =:= ?hd_3010_func_drop orelse TBid =:= ?hd_3011_func_drop orelse TBid =:= ?hd_3012_func_drop
    orelse TBid =:= ?hd_3017_func_drop ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(Aim, Lists, 0),
    case lists:keyfind(Aim, 1, Reward) of
        _ when BuyNum =< 0 ->
            {error, ?T("道具不足无法购买")};
        {Aim, LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, _BStr} when Num + BuyNum > LimitNum ->
            {error, ?T("剩余兑换次数不足")};
        {Aim, _LimitNum, ExpendId, ExpendNum, Award, _IsLable, _BStr} ->
            Loss = format:val_to_loss([{ExpendId, ExpendNum * BuyNum}], holiday_item),
            Gain = format:val_to_gain([{IdT, NumT * BuyNum} || {IdT, NumT} <- Award], holiday_item),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("兑换购买:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, Num + BuyNum}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        false ->
            {error, ?T("信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_3006_func_partner, camp_id = CampId, bid = Bid, reward = Reward}, Role = #role{id = RoleId, name = Name}, PartnerBid, _Arg) ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(PartnerBid, Lists, 0),
    case lists:keyfind(PartnerBid, 1, Reward) of
        {PartnerBid, Aim, _ExpendId, _ExpendNum, _Award, _} when Num >= Aim ->
            {error, ?T("该神将已购买")};
        {PartnerBid, _Aim, ExpendId, ExpendNum, Award, _} ->
            Loss = format:val_to_loss([{ExpendId, ExpendNum}], holiday_partner),
            Gain = format:val_to_gain(Award, holiday_partner),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, ?log_partner, util:fbin("神将活动购买:~w", [PartnerBid])),
                    NRole2 = partner:add_partners(NRole, PartnerBid, skip),
                    NewList = lists:keystore(PartnerBid, 1, Lists, {PartnerBid, Num + 1}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole2, NewList, ExpireSec),
                    #partner_base_data{rare_type = RareType, name = PartnerName} = partner_data:get_base(PartnerBid),
                    Msg1 = {partner, {RareType, util:fbin(?T("神将·~ts"), [PartnerName])}},
                    Msg = color:msg(?T("~ts在~ts活动中获得了~ts，竟还获赠价值2440钻大礼包！可谓实力暴涨.~ts"), [{name, RoleId, Name}, {string, {blue, ?T("神将热卖")}}, Msg1, {href, {?click_type_holiday_fun_partner, green, [?hd_93006_func_partner], ?T("【前往兑换】")}}]),
                    notice:broadcast(rumor, Msg),

                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        false ->
            {error, ?T("神将信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_3007_func_honor, camp_id = CampId, bid = Bid, reward = [{_, Reward}]}, Role, Id, _Arg) ->
    {AllAwardStaus, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Status = list_util:keyfind(Id, Lists, 0),
    case lists:keyfind(Id, 1, Reward) of
        {Id, _, _, _Award} when Status == ?holiday_status_not ->
            {error, ?T("未激活该奖励")};
        {Id, _, _, _Award} when Status == ?holiday_status_after ->
            {error, ?T("该奖励已领取")};
        {Id, _, _, Award} when Status == ?holiday_status_act ->
            Gain = format:val_to_gain(Award, holiday_func_honor),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?log_hd_func_honor, util:fbin("称号礼活动领取:~w", [Id])),
                    NewList = lists:keystore(Id, 1, Lists, {Id, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {AllAwardStaus, NewList}, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        false ->
            {error, ?T("神将信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_3009_func_groupon, camp_id = CampId, bid = Bid, end_time = EndTime}, Role, Id, _Arg) ->
    Now = date:unixtime(),
    {Status, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case EndTime - Now > ?day_s of  %% 活动最后一天为兑换奖励
        true ->
            case holiday_groupon_data:reward({CampId, Id}) of
                {Reward, Gold, Limit, AllLimit} ->
                    case list_util:keyfind(Id, 1, GetAimList, {Id, 0, 0, []}) of
                        {Id, Count, _AllCount, _} when Limit =/= 0 andalso Count >= Limit ->
                            {error, ?T("该物品已售罄")};
                        {Id, _Count, AllCount, _} when AllLimit =/= 0 andalso AllCount >= AllLimit ->
                            {error, ?T("该物品已售罄")};
                        {Id, Count, AllCount, BuyList}  ->
                            case holiday_groupon:current_discount(CampId, Id) of
                                Discount when is_integer(Discount) ->
                                    NewGold = util:round(Gold * Discount / 1000),
                                    Loss = format:val_to_loss([{?assets_gold, NewGold}], holiday_func_groupon),
                                    Gain = format:val_to_gain(Reward, holiday_func_groupon),
                                    GL = Loss ++ Gain,
                                    case role_gain:do_notice(Role, GL) of
                                        {ok, NRole} ->
                                            log:log_gain(GL, Role, NRole, ?LS("运营活动_团购"), util:fbin("团购活动购买Id:~w，现价~w", [Id, NewGold])),
                                            NewList = lists:keystore(Id, 1, GetAimList, {Id, Count + 1, AllCount + 1, [NewGold|BuyList]}),
                                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {Status, NewList}, ExpireSec),
                                            holiday_groupon:add(Id),
                                            holiday:push_bid_can_reward(NewRole, Bid),
                                            holiday_lib:push_holiday_one(NewRole, Bid),
                                            {ok, <<>>, NewRole};
                                        {false, #loss{msg = Msg}} ->
                                            {error, Msg};
                                        {false, #gain{msg = Msg}} ->
                                            {error, Msg}
                                    end;
                                _ ->
                                    {error, ?T("暂时无法购买")}
                            end;
                        _ ->
                            {error, ?T("购买信息出错")}
                    end;
                _ ->
                    {error, ?T("物品不存在")}
            end;
        _ ->
            case Status =:= 0 andalso Id =:= 0 of
                true ->
                    {Rebate, _} = holiday_groupon:reward_info(Holiday, Role),
                    Gain = format:val_to_gain([{?assets_gold, Rebate}], holiday_func_groupon),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("运营活动_团购"), util:fbin("团购共领取返利~w", [Rebate])),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, NRole, {1, GetAimList}, ExpireSec),
                            holiday:push_bid_can_reward(NewRole, Bid),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, <<>>, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {error, Msg}
                    end;
                _ ->
                    {error, ?T("返利已领取")}
            end
    end;
take(Holiday = #holiday{tbid = TBid, camp_id = CampId, bid = Bid, reward = Reward}, Role, Aim, _Arg) when TBid == ?hd_3013_func_star_up1 orelse TBid == ?hd_3014_func_star_up2 ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    {FinishCount, AwardCount} = list_util:keyfind(Aim, Lists, {0, 0}),
    case lists:keyfind(Aim, 1, Reward) of
        _ when FinishCount =< AwardCount ->
            {error, ?T("没有可领取的奖励")};
        {Aim, MaxCount, _NeedStart, _Award, _BStr} when AwardCount >= MaxCount ->
            {error, ?T("奖励已全部领取")};
        {Aim, _MaxCount, _NeedStart, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_func_honor),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_融合祝福"), util:fbin("融合祝福奖励领取:~w 第几次领取:~w 当前触发了几次:~w", [Aim, AwardCount, FinishCount])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, {FinishCount, AwardCount + 1}}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(Holiday = #holiday{title = Name, tbid = TBid, camp_id = CampId, bid = Bid, reward = [_, Reward]}, Role, Aim, BuyNum)
    when TBid =:= ?hd_3018_func_lantern_adventure->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(Aim, Lists, 0),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    case lists:keyfind(Aim, 1, Reward) of
        _ when BuyNum =< 0 ->
            {error, ?T("道具不足无法购买")};
        {Aim, LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, _NeedDay, _BStr} when Num + BuyNum > LimitNum ->
            {error, ?T("剩余兑换次数不足")};
        {Aim, _LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, NeedDay, _BStr} when DoDay < NeedDay ->
            {error, ?T("商品未到天数 不能购买")};
        {Aim, _LimitNum, ExpendId, ExpendNum, Award, _IsLable, _NeedDay, _BStr} ->
            Flag =
            case item_data:get(ExpendId) of
                #item_base{gain_type = ?item_gain_type_to_holiday} -> holiday_item;
                _ -> item_base_id
            end,
            Loss = format:val_to_loss([{ExpendId, ExpendNum * BuyNum}], Flag),
            Gain = format:val_to_gain([{IdT, NumT * BuyNum} || {IdT, NumT} <- Award], Flag),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("兑换购买:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, Num + BuyNum}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("信息不存在")}
    end;
take(Holiday = #holiday{title = Name, tbid = TBid, camp_id = CampId, bid = Bid, reward = [_, Reward]}, Role, Aim, BuyNum)
    when TBid =:= ?hd_3031_func_lantern_adventure->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(Aim, Lists, 0),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure1'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    case lists:keyfind(Aim, 1, Reward) of
        _ when BuyNum =< 0 ->
            {error, ?T("道具不足无法购买")};
        {Aim, LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, _NeedDay, _BStr} when Num + BuyNum > LimitNum ->
            {error, ?T("剩余兑换次数不足")};
        {Aim, _LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, NeedDay, _BStr} when DoDay < NeedDay ->
            {error, ?T("商品未到天数 不能购买")};
        {Aim, _LimitNum, ExpendId, ExpendNum, Award, _IsLable, _NeedDay, _BStr} ->
            Flag =
                case item_data:get(ExpendId) of
                    #item_base{gain_type = ?item_gain_type_to_holiday} -> holiday_item;
                    _ -> item_base_id
                end,
            Loss = format:val_to_loss([{ExpendId, ExpendNum * BuyNum}], Flag),
            Gain = format:val_to_gain([{IdT, NumT * BuyNum} || {IdT, NumT} <- Award], Flag),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("兑换购买:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, Num + BuyNum}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("信息不存在")}
    end;
take(Holiday = #holiday{title = Name, tbid = TBid, camp_id = CampId, bid = Bid, reward = [_, Reward]}, Role, Aim, BuyNum)
    when TBid =:= ?hd_3032_func_lantern_adventure->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(Aim, Lists, 0),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure2'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    case lists:keyfind(Aim, 1, Reward) of
        _ when BuyNum =< 0 ->
            {error, ?T("道具不足无法购买")};
        {Aim, LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, _NeedDay, _BStr} when Num + BuyNum > LimitNum ->
            {error, ?T("剩余兑换次数不足")};
        {Aim, _LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, NeedDay, _BStr} when DoDay < NeedDay ->
            {error, ?T("商品未到天数 不能购买")};
        {Aim, _LimitNum, ExpendId, ExpendNum, Award, _IsLable, _NeedDay, _BStr} ->
            Flag =
                case item_data:get(ExpendId) of
                    #item_base{gain_type = ?item_gain_type_to_holiday} -> holiday_item;
                    _ -> item_base_id
                end,
            Loss = format:val_to_loss([{ExpendId, ExpendNum * BuyNum}], Flag),
            Gain = format:val_to_gain([{IdT, NumT * BuyNum} || {IdT, NumT} <- Award], Flag),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("兑换购买:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, Num + BuyNum}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("信息不存在")}
    end;
take(Holiday = #holiday{title = Name, tbid = TBid, camp_id = CampId, bid = Bid, reward = [_, Reward]}, Role, Aim, BuyNum)
    when TBid =:= ?hd_3033_func_lantern_adventure->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(Aim, Lists, 0),
    OpenDay = date:open_srv_day(),
    {_, HolidayOpenDay} = sys_env:get('holiday_lantern_adventure3'),
    DoDay = max(1, OpenDay - HolidayOpenDay + 1),
    case lists:keyfind(Aim, 1, Reward) of
        _ when BuyNum =< 0 ->
            {error, ?T("道具不足无法购买")};
        {Aim, LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, _NeedDay, _BStr} when Num + BuyNum > LimitNum ->
            {error, ?T("剩余兑换次数不足")};
        {Aim, _LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, NeedDay, _BStr} when DoDay < NeedDay ->
            {error, ?T("商品未到天数 不能购买")};
        {Aim, _LimitNum, ExpendId, ExpendNum, Award, _IsLable, _NeedDay, _BStr} ->
            Flag =
                case item_data:get(ExpendId) of
                    #item_base{gain_type = ?item_gain_type_to_holiday} -> holiday_item;
                    _ -> item_base_id
                end,
            Loss = format:val_to_loss([{ExpendId, ExpendNum * BuyNum}], Flag),
            Gain = format:val_to_gain([{IdT, NumT * BuyNum} || {IdT, NumT} <- Award], Flag),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("兑换购买:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, Num + BuyNum}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_3020_func_work_start, camp_id = CampId, bid = Bid, reward = Reward, start_time = StartTime}, Role = #role{reg_time = RegTime}, Id, _Arg) ->
    Now = date:unixtime(),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Days = date:diff(day, Now, StartTime) + 1,
    Status = list_util:keyfind(Id, Lists, ?holiday_status_not),
    Time_4_5 = 1585929600 + 86400,
    case lists:keyfind(Id, 1, Reward) of
        {Id, _Award, _} when Status == ?holiday_status_not andalso Id > Days ->
            {error, ?T("未达奖励领取时间")};
        {Id, _Award, _} when Status == ?holiday_status_after ->
            {error, ?T("福利已领取，下周再接再厉")};
        {Id, Award, _} when Id =:= Days orelse (CampId =:= 49994 andalso Id =:= 1 andalso RegTime < Time_4_5) ->
            Gain = format:val_to_gain(Award, holiday_3020_func),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("开工福利"), util:fbin("开工福利活动领取:~w", [Id])),
                    NewList = lists:keystore(Id, 1, Lists, {Id, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        {_, _, _} ->
            {error, ?T("领取时间已过，请下周再来")};
        false ->
            {error, ?T("活动信息不存在")}
    end;
take(Holiday = #holiday{title = Name, tbid = ?hd_3023_func_login_activity, camp_id = CampId, bid = Bid, reward = [LossGold, AddCount, Reward, BuyLists], start_time = StartTime}, Role, Id, Arg) ->
    {Count, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    case Id =:= 0 of
        true ->
            Now = date:unixtime(),
            Day = date:day_diff(StartTime, Now) + 1,
            BuyCount = var:get_var(Role, day, ?var_day_holiday_login_activity_buy, 0),
            case lists:keyfind(Day, 1, BuyLists) of
                _ when Arg =< 0 ->
                    {error, ?T("请选择购买数量")};
                {_, BuyLimit} when BuyCount + Arg > BuyLimit ->
                    {error, ?T("超出限购数量")};
                {_, _} ->
                    Loss = format:val_to_loss([{?assets_gold, LossGold * Arg}], holiday_activity),
                    case role_gain:do(Role, Loss) of
                        {false, #loss{msg = Msg}} ->
                            {error, Msg};
                        {ok, Role1} ->
                            log:log_gain(Loss, Role, Role1, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("购买活跃次数:~w", [Arg])),
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            Role2 = holiday_lib:set_tv_val(CampId, Role1, {Count + Arg * AddCount, GetAimList}, ExpireSec),
                            NewBuyCount = BuyCount + Arg,
                            NewRole = var:set_var(Role2, day, ?var_day_holiday_login_activity_buy, NewBuyCount),
                            holiday:push_bid_can_reward(NewRole, Bid),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            notice:assets([#gain{label = item_base_id, val = [{80221, 1, Arg * AddCount}]}]),
                            {ok, <<>>, NewRole}
                    end;
                _ ->
                    {error, ?T("本日无法购买")}
            end;
        _ ->
            Status = case lists:member(Id, GetAimList) of
                         true -> ?holiday_status_after;
                         _ -> ?holiday_status_not
                     end,
            case lists:keyfind(Id, 1, Reward) of
                _ when Status == ?holiday_status_after ->
                    {error, ?T("奖励已领取")};
                {Id, LimitCount, _} when Status == ?holiday_status_not andalso LimitCount > Count ->
                    {error, ?T("未达到活跃值哟")};
                {Id, _, Items} when Status == ?holiday_status_not ->
                    Gain = format:val_to_gain(Items, holiday_activity),
                    case role_gain:do_notice(Role, Gain) of
                        {false, #gain{msg = Msg}} ->
                            {error, Msg};
                        {ok, Role1} ->
                            log:log_gain(Gain, Role, Role1, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("领取活跃奖励:~w", [Id])),
                            NewGetAimList = [Id | GetAimList],
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewRole = holiday_lib:set_tv_val(CampId, Role1, {Count, NewGetAimList}, ExpireSec),
                            holiday:push_bid_can_reward(NewRole, Bid),
                            holiday_lib:push_holiday_one(NewRole, Bid),
                            {ok, <<>>, NewRole}
                    end;
                _ ->
                    {error, ?T("活动信息不存在")}
            end
    end;
take(Holiday = #holiday{tbid = ?hd_3025_func_break_egg, camp_id = CampId, bid = Bid, reward = Reward}, Role, Aim, _Arg) ->
    {Count, Lists} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Status = list_util:keyfind(Aim, Lists, ?holiday_status_not),
    case lists:keyfind(Aim, 1, Reward) of
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_not ->
            {error, ?T("未激活该奖励")};
        {Aim, _NeedCount, _Award, _BStr} when Status == ?holiday_status_after ->
            {error, ?T("该奖励已领取")};
        {Aim, _NeedCount, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_func_coin),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_累计砸蛋"), util:fbin("领取奖励:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {Count, NewList}, ExpireSec),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_3026_func_star_up_specific, camp_id = CampId, bid = Bid, reward = Reward}, Role, Aim, _Arg)->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    {FinishCount, AwardCount} = list_util:keyfind(Aim, Lists, {0, 0}),
    case lists:keyfind(Aim, 1, Reward) of
        _ when FinishCount =< AwardCount ->
            {error, ?T("没有可领取的奖励")};
        {Aim, MaxCount, _NeedPartnerBid, _NeedStart, _Award, _BStr} when AwardCount >= MaxCount ->
            {error, ?T("奖励已全部领取")};
        {Aim, _MaxCount, _NeedPartnerBid, _NeedStart, Award, _BStr} ->
            Gain = format:val_to_gain(Award, holiday_func_star_up),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("运营活动_英雄觉醒"), util:fbin("英雄觉醒奖励领取:~w 第几次领取:~w 当前触发了几次:~w", [Aim, AwardCount, FinishCount])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, {FinishCount, AwardCount + 1}}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("奖励信息不存在")}
    end;
take(Holiday = #holiday{tbid = TBid, title = Name, camp_id = CampId, bid = Bid, reward = [_, _, Reward]}, Role, Aim, BuyNum)
    when TBid =:= ?hd_3029_snatch orelse TBid =:= ?hd_3037_func_petard orelse TBid =:= ?hd_3049_func_valentines ->
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Num = list_util:keyfind(Aim, Lists, 0),
    case lists:keyfind(Aim, 1, Reward) of
        _ when BuyNum =< 0 ->
            {error, ?T("道具不足无法购买")};
        {Aim, LimitNum, _ExpendId, _ExpendNum, _Award, _IsLable, _BStr} when Num + BuyNum > LimitNum ->
            {error, ?T("剩余兑换次数不足")};
        {Aim, _LimitNum, ExpendId, ExpendNum, Award, _IsLable, _BStr} ->
            Loss = format:val_to_loss([{ExpendId, ExpendNum * BuyNum}], holiday_item),
            Gain = format:val_to_gain([{IdT, NumT * BuyNum} || {IdT, NumT} <- Award], holiday_item),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss++Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("兑换购买:~w", [Aim])),
                    NewList = lists:keystore(Aim, 1, Lists, {Aim, Num + BuyNum}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
%%                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        false ->
            {error, ?T("信息不存在")}
    end;
take(Holiday = #holiday{tbid = ?hd_3038_advance, camp_id = CampId, bid = Bid, reward = Reward}, Role, 0, _Arg) ->   %% 该活动只配置一个奖励，所以ID固定为0
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Gain = format:val_to_gain(Reward, holiday_3038_func),
    case lists:keyfind(0, 1, Lists) of
        false ->
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    log:log_gain(Gain, Role, NRole, ?LS("活动预告"), util:fbin("活动预告活动领取:~w", [0])),
                    NewList = lists:keystore(0, 1, Lists, {0, ?holiday_status_after}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
                    holiday:push_bid_can_reward(NewRole, Bid),
                    holiday_lib:push_holiday_one(NewRole, Bid),
                    {ok, <<>>, NewRole};
                {false, #loss{msg = Msg}} ->
                    {error, Msg};
                {false, #gain{msg = Msg}} ->
                    {error, Msg}
            end;
        _ ->
            {error, ?T("没有可领取的奖励")}
    end;
take(Holiday = #holiday{tbid = ?hd_3040_monopoly}, Role, Aim, BuyNum) ->
    case exchange:holiday_buy(Role, Aim, BuyNum, Holiday) of
        {ok, NRole} ->
            {ok, <<>>, NRole};
        {false, Msg} ->
            {error, Msg};
        _ ->
            {error, ?T("暂时无法购买")}
    end;
take(Holiday = #holiday{tbid = ?hd_3043_func_carnival, camp_id = CampId, bid = Bid, reward = [_, Reward]}, Role = #role{id = {Rid, _}, platform = Platform, zone_id = ZoneId}, _, CardId0) ->
    {IsPoint, AwardId, UseList} = case holiday_lib:get_tv_val(CampId, Bid, Role) of
                             {IsPointT, AwardIdT} -> {IsPointT, AwardIdT, []};
                             {IsPointT, AwardIdT, UseListT} -> {IsPointT, AwardIdT, UseListT};
                             Temp -> Temp
                         end,
    DoAwardId = AwardId + 1,
    case lists:member(CardId0, UseList) of
        true -> {error, ?T("已领取该礼包码")};
        _ ->
            case lists:keyfind(AwardId + 1, 1, Reward) of
                {DoAwardId, Award} ->
                    CardId = ?l2b([string_util:trim(?b2l(CardId0))]),
                    Url = lists:concat(["http://weekly-sszg.shiyuegame.com/api.php/pf/carnival/check"]),
                    Time = date:unixtime(),
                    Key = "He952ae2a6ea8cdG7410j6T42d7ce32",
                    Sign = string_util:md5(lists:concat([Rid, ?b2l(Platform), ZoneId, Time, ?b2l(CardId), Key])),
                    List = [{platform, Platform}, {time, Time}, {sign, Sign}, {zone_id, ZoneId}, {no, CardId}, {role_id, Rid}, {card_no, CardId}],
                    Body = game_lib:to_url_body_str(List),
                    ?DEBUG("~ts==>~ts", [Url, Body]),
                    case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                        {ok, {_StatusLine, _Headers, RtnBody}} ->
                            case catch ejson:decode(RtnBody) of
                                {[{<<"error">>, 666}, {<<"msg">>, {L}}]} ->
                                    {_, CardNum} = lists:keyfind(<<"card_no">>, 1, L),
                                    GL = format:val_to_gain(Award, carnival_card_make),
                                    Title = ?T("【时空胶囊】奖励补发"),
                                    Content = ?T("这是您补发的【时空胶囊】奖励，请查收"),
                                    {ok, NRole, #gain_loss_opts{return_gl = RetGL}} = role_gain:do_mail(Role, GL, Title, Content, ?mail_carnival_award),
                                    notice:assets(RetGL),
                                    log:log_gain(GL, Role, NRole, ?log_media_card, util:fbin("领取嘉年华奖励card_id=~s,CardNum=~w", [CardId, CardNum])),

                                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {IsPoint, DoAwardId, [CardId0 | UseList]}, ExpireSec),
                                    holiday:push_bid_can_reward(NewRole, Bid),
                                    holiday_lib:push_holiday_one(NewRole, Bid),

                                    {ok, <<>>, NewRole};
                                {[{<<"error">>, _},{<<"msg">>, Msg}]} when is_binary(Msg) ->
                                    {error, Msg};
                                _ ->
                                    ?ERR("ret==>~ts", [RtnBody]),
                                    {error, ?T("领取失败")}
                            end;
                        {error, _Reason} ->
                            ?ERR("领取媒体卡接口提交异常~w", [_Reason]),
                            {error, ?T("领取失败")};
                        Any ->
                            ?ERR("领取媒体卡接口提交异常~w", [Any]),
                            {error, ?T("领取失败")}
                    end;
                _ ->
                    {error, ?T("奖励已领完")}
            end
    end;

take(#holiday{bid = Bid}, Role, Aim, Arg) ->
    ?ERR("[~ts]无法领取奖励[Bid:~w][Aim:~w][Arg:~w]", [Role#role.name, Bid, Aim, Arg]),
    {error, <<>>}.

%% @doc 零点更新
-spec zero_flush(#role{}, #holiday{}) -> #role{}.
zero_flush(Role = #role{}, Holiday = #holiday{tbid = ?hd_3009_func_groupon, camp_id = CampId, bid = Bid, end_time = EndTime}) ->
    {Status, GetAimList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        true ->
            {Rebate, _} = holiday_groupon:reward_info(Holiday, Role),
            case Status =:= 0 andalso Rebate =/= 0 of
                true ->
                    Title = ?T("团购活动返利"),
                    Content = ?T("亲爱的冒险者大人，您在团购活动中的返利奖励未领取，现返还如下："),
                    Remark = ?LS("运营活动_团购"),
                    Assets = [{?assets_gold, Rebate}],
                    {ok, NRole} = mail:add(Role, {Title, Content, Assets, [], Remark, ?day_s + date:unixtime()}),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, {1, GetAimList}, ExpireSec),
                    NewRole;
                _ ->
                    Role
            end;
        _ ->
            NewGetAimList = [ {Aim, 0, AllBuyCount, AccL} || {Aim, _, AllBuyCount, AccL} <- GetAimList ],
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            NRole = holiday_lib:set_tv_val(CampId, Role, {Status, NewGetAimList}, ExpireSec),
            NRole
    end;
zero_flush(Role = #role{}, Holiday = #holiday{tbid = TBid, camp_id = CampId, bid = Bid, reward = Reward, end_time = EndTime}) when TBid == ?hd_3013_func_star_up1 orelse TBid == ?hd_3014_func_star_up2 ->
    List = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        true ->
            Fun = fun({Aim, MaxCount, _NeedStart, Award, _BStr}, {Acc1, Acc2}) ->
                {FinishCount, AwardCount} = list_util:keyfind(Aim, List, {0, 0}),
                case FinishCount > AwardCount of
                    true ->
                        FinishCount2 = min(MaxCount, FinishCount),
                        AddAcc1 = [{ItemId, ItemNum * (FinishCount2 - AwardCount)} || {ItemId, ItemNum} <- Award],
                        NAcc1 = item_lib:merge(Acc1, AddAcc1),
                        NAcc2 = lists:keystore(Aim, 1, Acc2, {Aim, {FinishCount2, FinishCount2}}),
                        {NAcc1, NAcc2};
                    _ ->
                        {Acc1, Acc2}
                end
            end,
            {MailAward, NewList} = lists:foldl(Fun, {[], List}, Reward),

            case MailAward == [] of
                true ->
                    Role;
                _ ->
                    Mails =
                    case TBid == ?hd_3013_func_star_up1 of
                        true ->
                            Title = ?T("融合祝福奖励补发"),
                            Content = ?T("亲爱的冒险者大人，这是为您补发融合祝福活动未领取的奖励，请查收，祝您游戏愉快！"),
                            Remark = ?LS("融合祝福奖励补发"),
                            {Assets, Items} = format:split_assets_items(MailAward),
                            {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()};
                        _ ->
                            Title = ?T("升星有礼奖励补发"),
                            Content = ?T("亲爱的冒险者大人，这是为您补发升星有礼活动未领取的奖励，请查收，祝您游戏愉快！"),
                            Remark = ?LS("升星有礼奖励补发"),
                            {Assets, Items} = format:split_assets_items(MailAward),
                            {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()}
                    end,
                    {ok, NRole} = mail:add(Role, Mails),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
                    NewRole
            end;
        _ ->
            Role
    end;
zero_flush(Role = #role{}, Holiday = #holiday{tbid = ?hd_3021_func_full_reduction, camp_id = CampId, bid = Bid, reward = Reward}) ->
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    Lists = holiday_lib:get_tv_val(CampId, Bid, Role),
    Fun = fun({Aim, BuyNum}, Acc) ->
        case lists:keyfind(Aim, 1, Reward) of
            {_Aim, _Name, _ItemId, _ItemNum, _Price, _LimitCount, 2} ->
                [{Aim, BuyNum} | Acc];
            _ ->
                Acc
        end
    end,
    NewList = lists:foldl(Fun, [], Lists),
    NewRole = holiday_lib:set_tv_val(CampId, Role, NewList, ExpireSec),
    holiday_lib:push_holiday_one(NewRole, Bid),
    NewRole;
zero_flush(Role = #role{}, Holiday = #holiday{tbid = ?hd_3026_func_star_up_specific, camp_id = CampId, bid = Bid, reward = Reward, end_time = EndTime}) ->
    List = holiday_lib:get_tv_val(CampId, Bid, Role),
    Now = date:unixtime(),
    case Now >= EndTime of
        true ->
            Fun = fun({Aim, MaxCount, _NeedPartnerBid, _NeedStart, Award, _BStr}, {Acc1, Acc2}) ->
                {FinishCount, AwardCount} = list_util:keyfind(Aim, List, {0, 0}),
                case FinishCount > AwardCount of
                    true ->
                        FinishCount2 = min(MaxCount, FinishCount),
                        AddAcc1 = [{ItemId, ItemNum * (FinishCount2 - AwardCount)} || {ItemId, ItemNum} <- Award],
                        NAcc1 = item_lib:merge(Acc1, AddAcc1),
                        NAcc2 = lists:keystore(Aim, 1, Acc2, {Aim, {FinishCount2, FinishCount2}}),
                        {NAcc1, NAcc2};
                    _ ->
                        {Acc1, Acc2}
                end
            end,
            {MailAward, NewList} = lists:foldl(Fun, {[], List}, Reward),

            case MailAward == [] of
                true ->
                    Role;
                _ ->
                    Title = ?T("英雄觉醒奖励补发"),
                    Content = ?T("亲爱的冒险者大人，这是为您补发英雄觉醒活动未领取的奖励，请查收，祝您游戏愉快！"),
                    Remark = ?LS("英雄觉醒奖励补发"),
                    {Assets, Items} = format:split_assets_items(MailAward),
                    Mails = {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()},
                    {ok, NRole} = mail:add(Role, Mails),
                    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                    NewRole = holiday_lib:set_tv_val(CampId, NRole, NewList, ExpireSec),
                    NewRole
            end;
        _ ->
            Role
    end;
zero_flush(Role = #role{}, Holiday = #holiday{tbid = ?hd_3028_exchange, camp_id = CampId, bid = Bid}) -> % 杂货店刷新
    {_DayList, BuyList} = holiday_lib:get_tv_val(CampId, Bid, Role),
    ExpireSec = holiday_lib:get_tv_timeout(Holiday),
    NewRole2 = holiday_lib:set_tv_val(CampId, Role, {[], BuyList}, ExpireSec),
    holiday_lib:push_holiday_one(NewRole2, Bid),
    NewRole2;
zero_flush(Role, Holiday = #holiday{tbid = ?hd_3030_partner_rebirth}) -> % 重生
    case holiday_lib:check_cond(Role, Holiday) of
        true ->
%%            IsMail = var:get_var(Role, other, ?var_other_is_rebirth_phoenix, 0),
            IsMail = var:get_var(Role, other, ?var_other_is_rebirth_phoenix_pan, 0),
            case IsMail == 1 of
                true -> %% 已经发送过了
                    Role;
                _ ->
                    MailItem = [{10010, 10}],  %% 10个魂石
                    {Assets, Items} = format:split_assets_items(MailItem),
%%                    {ok, NRole} = mail:add(Role, {?T("系统邮件"), ?T("亲爱的冒险者大人：\n        由于您在6月20日维护之前将<div fontcolor=#c23f35>「菲尼克斯」</div>提升了至10星及以上，附件是小助手赠与您的【重生材料】，您可以前往<div fontcolor=#c23f35>【限时活动-凤凰重生】</div>页面进行使用，材料<div fontcolor=#c23f35>仅可用于「菲尼克斯」回退操作</div>，详情请前往活动页面查看\n【注意】可进行回退操作的时间段为：<div fontcolor=#c23f35>6月27日维护后至7月3日23:59</div>。过期后道具将回收，并无法进行回退操作"), Assets, Items, ?LS("运营活动_凤凰重生"), ?day_s(3) + date:unixtime()}),
                    {ok, NRole} = mail:add(Role, {?T("系统邮件"), ?T("亲爱的冒险者大人：\n        附件是小助手赠与您的【重生材料】，在2月13日维护之前将<div fontcolor=#c23f35>「潘」</div>提升了至10星及以上的玩家，可以前往<div fontcolor=#c23f35>【限时活动-限时重生】</div>页面进行使用，材料<div fontcolor=#c23f35>仅可用于「潘」回退操作</div>，详情请前往活动页面查看\n【注意】可进行回退操作的时间段为：<div fontcolor=#c23f35>2月13日维护后至2月19日23:59</div>。过期后道具将被销毁，并无法进行回退操作"), Assets, Items, ?LS("运营活动_潘重生"), ?day_s(3) + date:unixtime()}),
%%                    NewRole = var:set_var(NRole, other, ?var_other_is_rebirth_phoenix, 1),
                    NewRole = var:set_var(NRole, other, ?var_other_is_rebirth_phoenix_pan, 1),
                    NewRole
            end;
        _ ->
            Role
    end;
zero_flush(Role = #role{p_bag = Bag}, Holiday = #holiday{camp_id = CampId, end_time = EndTime, tbid = ?hd_3044_func_sprite_decompound, reward = [Bid]}) -> % 重生
    Role;
%%    Now = date:unixtime(),
%%    case EndTime =< (Now + ?day_s) of
%%        true ->
%%            case package:count(by_base_id, Bid, Bag) of
%%                {_, Count} when is_integer(Count) andalso Count > 0 ->
%%                    IsMail = holiday_lib:get_tv_val(CampId, Bid, Role),
%%                    case IsMail == 1 of
%%                        true -> %% 已经发送过了
%%                            Role;
%%                        _ ->
%%                            {ok, NRole} = mail:add(Role, {?T("精灵之魂过期提醒"), ?T("亲爱的冒险家，您背包中的精灵之魂即将过期，请及时使用！！！"), [], [], ?LS("精灵之魂过期提醒"), ?day_s(1) + date:unixtime()}),
%%                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
%%                            NewRole = holiday_lib:set_tv_val(CampId, NRole, ?true, ExpireSec),
%%                            NewRole
%%                    end;
%%                _ ->
%%                    Role
%%            end;
%%        _ ->
%%            Role
%%    end;
zero_flush(Role, _Holiday) ->
    Role.

%% @doc 设置活动邮件提醒
-spec set_timer(#holiday{}) -> ok.
set_timer(#holiday{title = Name, tbid = TBid, start_time = _StartTime, end_time = EndTime, reward = [_, _, _, NeedId, _], camp_id = CampId, condition = Conds})
    when TBid =:= ?hd_3003_func_drop orelse TBid =:= ?hd_3010_func_drop orelse TBid =:= ?hd_3011_func_drop orelse TBid =:= ?hd_3012_func_drop
    orelse TBid =:= ?hd_3017_func_drop->
    Now = date:unixtime(),
    NextTime = EndTime - Now - ?day_s(2),
    case NextTime > 0 of
        true ->
            {{Y, M, D}, _} = date:seconds_to_datetime(EndTime),
            DataMsg = {string, {red, util:fbin(?T("~w年~w月~w日"), [Y, M, D])}},
            GMail = #gmail{id = {hd_func_drop,TBid,Now}, subject = util:fbin(?T("~ts活动结束通知"), [Name]),
%%                content = color:msg(?T("亲爱的冒险者大人：\n     本期「限时兑换」活动已结束，挂机战斗已不再掉落~ts。活动商城将在~ts年~ts月~ts日后完全关闭，关闭后~ts将无法继续使用，请及时使用。"),
%%                    [{item, NeedId}, {red, Y}, {red, M}, {red, D}, {item, NeedId}]),
                content = color:msg(?T("亲爱的冒险者大人：\n     本期「~ts」活动已结束，挂机战斗已不再掉落~ts。活动商城将在~ts后完全关闭，关闭后~ts将无法继续使用，请及时使用。"),
                    [Name, {item, NeedId}, DataMsg, {item, NeedId}]),
                conds = Conds, source = ?mail_remark_holiday_drop},
            util:set_timer({hd_func_drop, CampId}, NextTime, {apply, {?MODULE, send_mail, [TBid, GMail]}});
        _ ->
            ok
    end;
set_timer(#holiday{tbid = TBid, camp_id = CampId}) when TBid =:= ?hd_3015_func_lantern_festival ->
    case sys_env:get('holiday_lantern_festival') of
        {CampId, _} ->
            skip;
        _ ->
            OpenDay = date:open_srv_day(),
            sys_env:set('holiday_lantern_festival', {CampId, OpenDay})
    end;
set_timer(#holiday{tbid = TBid, camp_id = CampId}) when TBid =:= ?hd_3018_func_lantern_adventure ->
    case sys_env:get('holiday_lantern_adventure') of
        {CampId, _} ->
            skip;
        _ ->
            OpenDay = date:open_srv_day(),
            sys_env:set('holiday_lantern_adventure', {CampId, OpenDay})
    end;
set_timer(#holiday{tbid = TBid, camp_id = CampId}) when TBid =:= ?hd_3031_func_lantern_adventure ->
    case sys_env:get('holiday_lantern_adventure1') of
        {CampId, _} ->
            skip;
        _ ->
            OpenDay = date:open_srv_day(),
            sys_env:set('holiday_lantern_adventure1', {CampId, OpenDay})
    end;
set_timer(#holiday{tbid = TBid, camp_id = CampId}) when TBid =:= ?hd_3032_func_lantern_adventure ->
    case sys_env:get('holiday_lantern_adventure2') of
        {CampId, _} ->
            skip;
        _ ->
            OpenDay = date:open_srv_day(),
            sys_env:set('holiday_lantern_adventure2', {CampId, OpenDay})
    end;
set_timer(#holiday{tbid = TBid, camp_id = CampId}) when TBid =:= ?hd_3033_func_lantern_adventure ->
    case sys_env:get('holiday_lantern_adventure3') of
        {CampId, _} ->
            skip;
        _ ->
            OpenDay = date:open_srv_day(),
            sys_env:set('holiday_lantern_adventure3', {CampId, OpenDay})
    end;
set_timer(#holiday{camp_id = CampId, tbid = ?hd_3016_func_make}) ->
    case sys_env:get(holiday_rule_make, []) of
        List when is_list(List) ->
            case lists:keyfind(CampId, 1, List) of
                false ->
                    OpenDay = date:open_srv_day(),
                    case holiday_make_data:reward_group({CampId, OpenDay}) of
                        GroupId when is_integer(GroupId) ->
                            NewList = [{CampId, OpenDay, GroupId} | List],
                            sys_env:save(holiday_rule_make, NewList),
                            ok;
                        _ ->
                            ?ERR("【~w】材料制作活动不存在【~w】天的奖励", [CampId, OpenDay]),
                            skip
                    end;
                _ ->
                    skip
            end;
        _ERR ->
            ?ERR("材料制作活动取到奇怪的数据【~w】", [_ERR]),
            skip
    end;
set_timer(_Holiday) ->
    ok.
send_mail(?hd_3003_func_drop, GMailT) ->
    Now = date:unixtime(),
    GMail =GMailT#gmail{start_time = Now, end_time = Now+?day_s(2)},
    mail:global_send(GMail),
    ok;
send_mail(?hd_3010_func_drop, GMailT) ->
    Now = date:unixtime(),
    GMail =GMailT#gmail{start_time = Now, end_time = Now+?day_s(2)},
    mail:global_send(GMail),
    ok;
send_mail(?hd_3011_func_drop, GMailT) ->
    Now = date:unixtime(),
    GMail =GMailT#gmail{start_time = Now, end_time = Now+?day_s(2)},
    mail:global_send(GMail),
    ok;
send_mail(?hd_3012_func_drop, GMailT) ->
    Now = date:unixtime(),
    GMail =GMailT#gmail{start_time = Now, end_time = Now+?day_s(2)},
    mail:global_send(GMail),
    ok;
send_mail(?hd_3017_func_drop, GMailT) ->
    Now = date:unixtime(),
    GMail =GMailT#gmail{start_time = Now, end_time = Now+?day_s(2)},
    mail:global_send(GMail),
    ok;
send_mail(_, _) ->
    ok.
