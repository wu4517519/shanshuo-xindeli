%%%-------------------------------------------------------------------
%%% yzq
%%% 神装抽奖
%%%-------------------------------------------------------------------
-module(holy_eqm_lottery).

%% API
-export([
        draw/4
        ,get_log/3
        ,broadcast/2
        ,push_base/1
        ,push_all_score/1
        ,take_reward/3
        ,set_lucky_sprites/3
        ,gm_test_refresh/5
        ,add_lucky_pro/2
        ,fire_open/2
        ,do_calc_score/1
        ,check_holy_score/2
        ]).
-export([
    gm_look_power/1
    ,gm_del_2020_3_5/1
    ,role_data/1
]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("recruit.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("timer.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("link.hrl").
-include("assets.hrl").
-include("vip.hrl").

%% gm查看神装战力
gm_look_power(#role{m_recruit = #m_recruit{all_score = AllScore}}) ->
    notice:alert(util:fbin(?T("神装战力为~w"), [AllScore])),
    ok.

%% 2030-3-5处理异常抽奖玩具道具
gm_del_2020_3_5(Role = #role{id = RoleId}) ->
    case role_data(RoleId) of
        {_, _, DoNum1, DoNum2} ->
            ItemId1 = 17210,
            ItemPrice1 = 135,
            ItemBasePrice1 = 150,
            ItemId2 = 17211,
            ItemPrice2 = 180,
            ItemBasePrice2 = 200,
            case dp_del_2020_3_5(Role, DoNum1, ItemId1, ItemPrice1, ItemBasePrice1) of
                {ok, Role1, AllLoss1} ->
                    case dp_del_2020_3_5(Role1, DoNum2, ItemId2, ItemPrice2, ItemBasePrice2) of
                        {ok, Role2, AllLoss2} ->
                            ?INFO("玩家[~ts]~w在bug扣除资产时成功，扣除石像1总次数:~w, 石像1扣除总道具~w, 扣除石像2总次数:~w, 石像2扣除总道具~w", [Role#role.name, RoleId, DoNum1, AllLoss1, DoNum2, AllLoss2]),
                            ?P("玩家[~ts]~w在bug扣除资产时成功，扣除石像1总次数:~w, 石像1扣除总道具~w, 扣除石像2总次数:~w, 石像2扣除总道具~w", [Role#role.name, RoleId, DoNum1, AllLoss1, DoNum2, AllLoss2]),
                            file:write_file("role_msg.txt", util:fbin("玩家[~ts]~w在bug扣除资产时成功，扣除石像1总次数:~w, 石像1扣除总道具~w, 扣除石像2总次数:~w, 石像2扣除总道具~w", [Role#role.name, RoleId, DoNum1, AllLoss1, DoNum2, AllLoss2])),
                            AllLoss = item_lib:merge(AllLoss1, AllLoss2),
                            AllItemNum1 = list_util:keyfind(ItemId1, AllLoss, 0),
                            AllItemNum2 = list_util:keyfind(ItemId2, AllLoss, 0),
                            HolyItemNum = list_util:keyfind(28, AllLoss, 0),
                            GoldNum = list_util:keyfind(3, AllLoss, 0),
                            XilianshiNum = list_util:keyfind(10030, AllLoss, 0),
                            Msg1 = get_del_msg(ItemId1, AllItemNum1),
                            Msg2 = get_del_msg(ItemId2, AllItemNum2),
                            Msg3 = get_del_msg(28, HolyItemNum),
                            Msg4 = get_del_msg(3, GoldNum),
                            Msg4_1 = get_del_msg(10030, XilianshiNum),
                            Msg5 = ?T("亲爱的冒险者大人：\n        由于您在天界祈祷时受到了调皮的小精灵干扰，导致您的祈祷出现了一些异常，很抱歉给您带来了困扰，目前该异常已经修复，并对异常获取的奖励做了如下处理：\n        对于已消耗信物参与十连祈祷的情况，我们将扣除正确的信物数量，道具不足将进行同等价值的神装碎片或钻石扣除，现已扣除您的"),
                            Msg6 = get_del_msg2([Msg1, Msg2, Msg3, Msg4_1, Msg4], <<>>),
                            Msg7 = ?T("\n        非常抱歉给您带来了不好的游戏体验，附件是小助手的一点心意，请您查收！\n        再次感谢冒险者大人的体谅，如有疑问，可尝试联系客服咨询详情，祝游戏愉快！"),
                            Title = ?T("天界祈祷异常补偿邮件"),
                            Msg = <<Msg5/binary, Msg6/binary, Msg7/binary>>,
                            {ok, MailRole} = mail:add(Role2, {Title, Msg, [{3, 1000}], [], ?LS("天界祈祷异常补偿邮件"), ?day_s(3) + date:unixtime()}),
                            VarRole = var:set_var(MailRole, other, ?var_other_holy_eqm_del_2020_3_5, {DoNum1, DoNum2, AllLoss}),
                            {ok, VarRole};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.
get_del_msg2([], Msg5) -> Msg5;
get_del_msg2([<<>> | Other], Msg5) -> get_del_msg2(Other, Msg5);
get_del_msg2([Msg | Other], <<>>) ->
    get_del_msg2(Other, Msg);
get_del_msg2([Msg | Other], Msg5) ->
    NMsg5 = <<Msg5/binary, <<", ">>/binary, Msg/binary>>,
    get_del_msg2(Other, NMsg5).
get_del_msg(_, 0) -> <<>>;
get_del_msg(17210, Num) -> color:msg(?T("大地信物道具*~ts个,"),[{string, {red, Num}}]);
get_del_msg(17211, Num) -> color:msg(?T("圣洁信物道具*~ts个"),[{string, {red, Num}}]);
get_del_msg(28, Num) -> color:msg(?T("神装碎片~ts个"),[{string, {red, Num}}]);
get_del_msg(3, Num) -> color:msg(?T("钻石~ts个"),[{string, {red, Num}}]);
get_del_msg(10030, Num) -> color:msg(?T("洗练石~ts个"),[{string, {red, Num}}]).
dp_del_2020_3_5(Role, 0, _ItemId, _ItemPrice, _BasePrice) ->
    {ok, Role, []};
dp_del_2020_3_5(Role = #role{id = Id, assets = #assets{gold = Gold, holy_eqm_coin = HolyEqmCoin}}, AllCount, ItemId, ItemPrice, BasePrice) ->
    LossItemNum =
    case package:count(by_base_id, ItemId, Role#role.p_bag) of
        {_, CountT} when CountT >= AllCount->
            AllCount;
        {_, CountT} when CountT > 0 ->
            CountT;
        _ -> 0
    end,

    NeedDelNum1 = AllCount - LossItemNum,
    NeedDelPrice1 = NeedDelNum1 * BasePrice,
    HolyPrice = HolyEqmCoin * 10,
    LoseHolyEqmCoinNum =
    case NeedDelNum1 > 0  of
        true when HolyPrice >= NeedDelPrice1->
            util:floor(NeedDelPrice1 / 10);
        true ->
            HolyEqmCoin;
        _ -> 0
    end,

    NeedDelPrice2 = NeedDelPrice1 - LoseHolyEqmCoinNum * 10,
    AllXilianshiNum =
        case package:count(by_base_id, 10030, Role#role.p_bag) of
            {_, CountTemp} ->
                CountTemp;
            _ -> 0
        end,
    XilianshiPrice = AllXilianshiNum * 50,
    DelXilianshiNum =
        case NeedDelPrice2 > 0  of
            true when XilianshiPrice >= NeedDelPrice2->
                util:floor(NeedDelPrice2 / 50);
            true ->
                AllXilianshiNum;
            _ -> 0
        end,

    NeedDelPrice3 = util:floor((NeedDelPrice2 - DelXilianshiNum * 50) * 0.9),
    LoseGoldNum =
    case Gold >= NeedDelPrice3 of
        true -> NeedDelPrice3;
        _ -> Gold
    end,
    AllLose = [{ItemId, LossItemNum}, {28, LoseHolyEqmCoinNum}, {10030, DelXilianshiNum}, {3, LoseGoldNum}],
    GL = format:val_to_loss(AllLose, dp_del_2020_3_5),
    case role_gain:do(Role, GL) of
        {ok, NRole} ->
            ?INFO("玩家[~ts]~w需要扣除资产:~w", [Role#role.name, Id, {AllCount, ItemId, ItemPrice, AllLose}]),
            {ok, NRole, AllLose};
        _ ->
            ?ERR("玩家在扣除资产时失败:~w", [{AllCount, ItemId, ItemPrice, AllLose}]),
            false
    end.

role_data({100,<<"9377ios_280">>})->{1,0,9,0};
role_data({1391,<<"symlf_2974">>})->{41,102,369,918};
role_data({15,<<"symix2_1320">>})->{16,0,144,0};
role_data({1515,<<"symlf_2957">>})->{1,0,9,0};
role_data({2218,<<"symix2_852">>})->{15,0,135,0};
role_data({2454,<<"symix_623">>})->{11,0,99,0};
role_data({2881,<<"symlf_2882">>})->{15,0,135,0};
role_data({359,<<"symlf_3001">>})->{40,0,360,0};
role_data({495,<<"symix2_1320">>})->{41,0,369,0};
role_data({53,<<"icebird_796">>})->{91,0,819,0};
role_data({717,<<"symix_1343">>})->{5,171,45,1539};
role_data({908,<<"9377_1388">>})->{21,0,189,0};
role_data({1062,<<"symlf_1646">>})->{0,54,0,486};
role_data({1083,<<"symlf_2496">>})->{0,171,0,1539};
role_data({110,<<"symlf_328">>})->{0,51,0,459};
role_data({1134,<<"symix_1117">>})->{0,21,0,189};
role_data({127,<<"symix2_281">>})->{0,30,0,270};
role_data({1285,<<"symix2_960">>})->{0,111,0,999};
role_data({1289,<<"symix2_1072">>})->{0,21,0,189};
role_data({1342,<<"symlf_2060">>})->{0,3,0,27};
role_data({1373,<<"icebird_174">>})->{0,131,0,1179};
role_data({1418,<<"symix_768">>})->{0,11,0,99};
role_data({1432,<<"symlf_2956">>})->{0,93,0,837};
role_data({1453,<<"symlf_2080">>})->{0,11,0,99};
role_data({1547,<<"symix2_233">>})->{0,11,0,99};
role_data({1579,<<"symix2_392">>})->{0,21,0,189};
role_data({1720,<<"symlf_376">>})->{0,171,0,1539};
role_data({1729,<<"symix2_1337">>})->{0,16,0,144};
role_data({1788,<<"9377_813">>})->{0,11,0,99};
role_data({1862,<<"symlf_2113">>})->{0,61,0,549};
role_data({1895,<<"symlf_2790">>})->{0,31,0,279};
role_data({194,<<"symix2_549">>})->{0,7,0,63};
role_data({1969,<<"symlf_2122">>})->{0,31,0,279};
role_data({204,<<"symix2_551">>})->{0,22,0,198};
role_data({2043,<<"symlf_2045">>})->{0,21,0,189};
role_data({2060,<<"9377_82">>})->{0,21,0,189};
role_data({2200,<<"9377_723">>})->{0,91,0,819};
role_data({2211,<<"symlf_2976">>})->{0,171,0,1539};
role_data({2311,<<"9377ios_115">>})->{0,21,0,189};
role_data({2439,<<"symix_671">>})->{0,91,0,819};
role_data({2633,<<"icebird_264">>})->{0,21,0,189};
role_data({2637,<<"symlf_954">>})->{0,4,0,36};
role_data({2641,<<"symlf_2020">>})->{0,11,0,99};
role_data({2681,<<"symlf_2938">>})->{0,171,0,1539};
role_data({2787,<<"symlf_2113">>})->{0,61,0,549};
role_data({2817,<<"symlf_1256">>})->{0,11,0,99};
role_data({2864,<<"icebird_95">>})->{0,40,0,360};
role_data({2881,<<"symlf_124">>})->{0,116,0,1044};
role_data({2957,<<"symix2_17">>})->{0,31,0,279};
role_data({303,<<"symlf_956">>})->{0,19,0,171};
role_data({3069,<<"symlf_2069">>})->{0,2,0,18};
role_data({3086,<<"icebird_95">>})->{0,11,0,99};
role_data({3107,<<"symlf_2608">>})->{0,21,0,189};
role_data({3546,<<"symlf_1869">>})->{0,11,0,99};
role_data({362,<<"symlf_1426">>})->{0,11,0,99};
role_data({391,<<"symix2_135">>})->{0,11,0,99};
role_data({4022,<<"symlf_1362">>})->{0,22,0,198};
role_data({404,<<"symlf_138">>})->{0,201,0,1809};
role_data({4080,<<"symlf_1302">>})->{0,51,0,459};
role_data({4197,<<"symlf_885">>})->{0,21,0,189};
role_data({4236,<<"symlf_697">>})->{0,126,0,1134};
role_data({424,<<"symlf_778">>})->{0,11,0,99};
role_data({432,<<"symix2_360">>})->{0,31,0,279};
role_data({4379,<<"symlf_1564">>})->{0,88,0,792};
role_data({48,<<"symlf_2938">>})->{0,153,0,1377};
role_data({4913,<<"symlf_2204">>})->{0,61,0,549};
role_data({585,<<"icebird_174">>})->{0,192,0,1728};
role_data({6,<<"symlf_2283">>})->{0,18,0,162};
role_data({61,<<"symix_938">>})->{0,11,0,99};
role_data({6116,<<"symlf_761">>})->{0,82,0,738};
role_data({6142,<<"symlf_761">>})->{0,11,0,99};
role_data({64616,<<"symix2_1">>})->{0,41,0,369};
role_data({692,<<"symix2_241">>})->{0,31,0,279};
role_data({710,<<"symix2_1058">>})->{0,11,0,99};
role_data({721,<<"symix_492">>})->{0,162,0,1458};
role_data({738,<<"symlf_266">>})->{0,21,0,189};
role_data({778,<<"icebird_174">>})->{0,171,0,1539};
role_data({781,<<"icebird_171">>})->{0,31,0,279};
role_data({900,<<"symlf_1470">>})->{0,11,0,99};
role_data({919,<<"icebird_174">>})->{0,160,0,1440};
role_data({920,<<"symlf_2113">>})->{0,110,0,990};
role_data({964,<<"symlf_356">>})->{0,11,0,99};
role_data({990,<<"symlf_1573">>})->{0,17,0,153};
role_data(_) -> undefined.

%% 判断是否有开启的
-spec fire_open(#role{}, atom()) -> ok.
fire_open(Role = #role{m_vip = #m_vip{lev = VipLev}, m_recruit = M = #m_recruit{all_score = OldScore}, partner_bag = #partner_bag{partner_list = PL}}, Type) ->
    {PL1, _} = list_util:split(5, lists:reverse(lists:keysort(#partner.power, PL))),
    AllScore = lists:sum([lists:sum([do_calc_score(I)|| I <- Eqms]) || #partner{holy_eqm = Eqms} <- PL1]),
    NewScore = max(OldScore, AllScore),
    NewM = M#m_recruit{all_score = NewScore},
    NRole = Role#role{m_recruit = NewM},
    case NewScore > OldScore of
        true ->
            Msg = util:fbin("vip=~w, 神装战力=~w", [VipLev, NewScore]),
            log:save(custom, {Role, <<"神装战力"/utf8>>, [{msg, Msg}]}),
            push_all_score(NRole);
        _ ->
            skip
    end,

    Group = holy_eqm_lottery_data:group_list(),
    Fun = fun(GroupId, {AccRole, Acc}) ->
        Stats = stats(GroupId, AccRole),
        case maps:get(is_open, Stats, 0) of
            ?true -> {AccRole, Acc};
            _ ->
                case check_open(AccRole, GroupId) of
                    ?true ->
                        NewStats = Stats#{is_open => ?true},
                        NewAccRole = update_stats(GroupId, NewStats, [], AccRole),
                        {NewAccRole, [GroupId | Acc]};
                    _ ->
                        {AccRole, Acc}
                end
        end
    end,
    {NewRole, PushIds} = lists:foldl(Fun, {NRole, []}, Group),
    case Type of
        login -> skip;
        _ when PushIds =/= [] -> push_base(NewRole);
        _ -> skip
    end,
    NewRole.

%% 推送基本数据
-spec push_base(#role{}) -> ok.
push_base(Role = #role{m_recruit = #m_recruit{lucky_holy_eqm = LuckyHoly}}) ->
    Group = holy_eqm_lottery_data:group_list(),
    FreeCount = var:get_var(Role, day, ?var_day_holy_eqm_lottery_free_count, 0),
    DayCounts = var:get_var(Role, day, ?var_day_holy_eqm_lottery_all_count, []),
    EndTime = date:unixtime() + date:now_diff(tomorrow, {0, 0, 0}),
    Fun = fun(GroupId, CliAcc) ->
            FreeTimes = holy_eqm_lottery_data:get_group_free(GroupId),
            EveryBaodiCount = holy_eqm_lottery_data:get_group_baodi(GroupId),
            Stats = stats(GroupId, Role),
            BaodiCount = maps:get(baodi_count, Stats, 0),
            GetAwardIds = maps:get(get_award_ids, Stats, []),
            AwardDrawTimes = maps:get(award_draw_times, Stats, 0),
            IsOpen = check_open(Role, GroupId),
            LuckyIds = list_util:keyfind(GroupId, LuckyHoly, []),
            DayCount = list_util:keyfind(GroupId, DayCounts, 0),
            [{GroupId, max(0, FreeTimes - FreeCount), util:if_true(FreeTimes > FreeCount, 0, EndTime), max(0, EveryBaodiCount - BaodiCount), LuckyIds, AwardDrawTimes, GetAwardIds, DayCount, IsOpen} | CliAcc]
        end,
    CliL = lists:foldl(Fun, [], Group),
    sys_conn:pack_send(25219, {CliL}),
    ok.

%% 推送战力前五神装总评分
-spec check_holy_score(#role{}, integer()) -> ok.
check_holy_score(#role{m_recruit = #m_recruit{all_score = AllScore}}, BuyCondit) ->
    AllScore >= BuyCondit.

%% 推送战力前五神装总评分
-spec push_all_score(#role{}) -> ok.
push_all_score(#role{m_recruit = #m_recruit{all_score = AllScore}}) ->
    sys_conn:pack_send(25232, {AllScore}),
    ok.
check_open(_, 1) -> ?true;
check_open(Role = #role{m_recruit = #m_recruit{all_score = AllScore}}, GroupId) ->
    Stats = stats(GroupId, Role),
    case maps:get(is_open, Stats, 0) of
        ?true -> ?true;
        _ ->
            case holy_eqm_lottery_data:get_group(GroupId) of
                #{open_cond := OpenCond} ->
                    case OpenCond =:= 0 of
                        true ->
                            ?true;
                        false ->
                            util:if_true(AllScore >= OpenCond, ?true, ?false)
                    end;
                _ ->
                    ?false
            end
    end.
do_calc_score(#item{base_id = Bid, main_attr = MainAttr, holy_eqm_attr = HolyEqmAttr}) ->
    Fun = fun({Attr, Num}, Acc) ->
        Score = util:ceil(partner_holy_eqm_data:get_holy_attr_score(Attr) * Num/1000),
        Score + Acc;
        ({Pos, Attr, NewVal}, Acc) ->
            case Pos >= 100 of
                true->
                    Acc;
                _ ->
                    Score = util:ceil(partner_holy_eqm_data:get_holy_attr_score(Attr) * NewVal/1000),
                    Score + Acc
            end
          end,
    AttrScore = lists:foldl(Fun, 0, MainAttr ++ HolyEqmAttr),
    BaseScore = partner_holy_eqm_data:get_holy_eqm_base_score(Bid),
    BaseScore + AttrScore.

%% @doc 领取奖励
-spec take_reward(#role{}, integer(), integer()) -> {ok, #role{}} | {false, bitstring()}.
take_reward(Role, GroupId, RewardId) ->
    case holy_eqm_lottery_data:get_baodi_reward(GroupId) of
        RewardList when is_list(RewardList) ->
            Stats = stats(GroupId, Role),
            GetAwardIds = maps:get(get_award_ids, Stats, []),
            AwardDrawTimes = maps:get(award_draw_times, Stats, 0),
            CanGetReward = [{Id, Reward}  || {Id, LimitTimes, Reward} <- RewardList, AwardDrawTimes >= LimitTimes, lists:member(Id, GetAwardIds) == false],
            case lists:keyfind(RewardId, 1, CanGetReward) of
                {RewardId, Award} ->
                    GL = format:val_to_gain(Award, holy_eqm_lottery_award),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole} ->
                            MaxTimes = lists:max([LimitTimes || {_, LimitTimes, _} <- RewardList]),
                            NewStats =
                                case [IdT || {IdT, _, _} <- RewardList, lists:member(IdT, [RewardId | GetAwardIds]) == false] of
                                    [] -> Stats#{get_award_ids => [], award_draw_times => max(0, (AwardDrawTimes - MaxTimes))};
                                    _ ->
                                        Stats#{get_award_ids => [RewardId | GetAwardIds]}
                                end,
                            NewRole = update_stats(GroupId, NewStats, [], NRole),
                            log:log_gain(GL, Role, NewRole, ?T("精灵抽奖领取次数奖励"), util:fbin("领取额外奖励Id:~w，当前次数:~w", [RewardId, AwardDrawTimes])),
                            push_base(NewRole),
                            {ok, NewRole}
                    end;
                _ ->
                    {false, ?T("该奖励不可领取")}
            end;
        _ ->
            {false, ?T("奖励不存在")}
    end.

%% @doc 设置幸运精灵
-spec set_lucky_sprites(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, bitstring()}.
set_lucky_sprites(Role = #role{m_recruit = M = #m_recruit{lucky_holy_eqm = LuckyHoly}}, GroupId, LuckyIds) ->
    LimitNum = holy_eqm_lottery_data:get_group_lucky_num(GroupId), %% 幸运精灵可设置上限
    LimitIds = holy_eqm_lottery_data:get_group_lucky_ids(GroupId), %% 幸运精灵可设置的BID
    Num1 = length(LuckyIds),
    Num2 = length(lists:usort([IdT || {_, IdT} <- LuckyIds, lists:member(IdT, LimitIds)])),
    Num3 = length(lists:usort([Pos || {Pos, _} <- LuckyIds])),
    Num4 = length([IdT || {_, IdT} <- LuckyIds, IdT == 0]),
    case Num1 == Num3 andalso Num1 == (Num2 + Num4) of
        true when Num1 =< LimitNum ->
            NewLuckyHoly = lists:keystore(GroupId, 1, LuckyHoly, {GroupId, LuckyIds}),
            NewM = M#m_recruit{lucky_holy_eqm = NewLuckyHoly},
            NewRole = Role#role{m_recruit = NewM},
            push_base(NewRole),

            LogId1 = list_util:keyfind(1, LuckyIds, 0),
            LogId2 = list_util:keyfind(2, LuckyIds, 0),
            LogId3 = list_util:keyfind(3, LuckyIds, 0),
            LogId4 = list_util:keyfind(4, LuckyIds, 0),
            Msg = util:fbin("1=~w, 2=~w, 3=~w, 4=~w", [LogId1, LogId2, LogId3, LogId4]),
            log:save(custom, {Role, util:fbin("神装许愿情况-~w", [GroupId]), [{msg, Msg}]}),

%%            [do_day_log(IdT, NewRole) || IdT <- LuckyIds],
            {ok, NewRole};
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 召唤
-spec draw(#role{}, integer(), integer(), integer()) -> {ok, #role{}} | {false, binary()}.
draw(Role, GroupId, Times, CostType) ->
    case check_cond(Role, GroupId, Times, CostType) of
        {ok, Data} ->
            do_draw(Role, Data, Times, CostType);
        {false, Msg} ->
            {false, Msg}
    end.
do_draw(Role, GroupData, Times = ?recruit_type_once, CostType = ?recruit_cost_type_free) -> % 免费单抽
    UsedFreeTimes = var:get_var(Role, day, ?var_day_holy_eqm_lottery_free_count, 0),
    FreeTimes = maps:get(free_times, GroupData, 0),
    case FreeTimes > 0 of
        true ->
            case FreeTimes > UsedFreeTimes of
                true ->
                    draw_by_free(Role, GroupData, Times, CostType, UsedFreeTimes);
                _ -> {false, ?T("今日免费次数已用完")}
            end;
        _ ->
            {false, ?T("该石像不能免费祈祷")}
    end;
do_draw(Role, GroupData = #{group_id := GroupId}, Times, CostType) ->
    {LossItems, GainItems} = calc_gl(Times, CostType, GroupData),
    Loss = format:val_to_loss(LossItems, holy_eqm_lottery),
    case Loss of
        [_ | _] ->
            Gains = format:val_to_gain(GainItems, holy_eqm_lottery),
            GL = Loss ++ Gains,
            case draw_process(Role, GroupData, CostType, Times, GL) of
                {ok, NewRole} ->
                    case Times == ?recruit_type_once of
                        true ->
                            log:save(join, {NewRole, ?LS("产出类玩法"), util:fbin(?LS("单抽~w库神装抽奖"), [GroupId])});
                        _ ->
                            log:save(join, {NewRole, ?LS("产出类玩法"), util:fbin(?LS("十连~w库神装抽奖"), [GroupId])})
                    end,
                    DayCount = var:get_list_val(NewRole, day, ?var_day_holy_eqm_lottery_all_count, GroupId, 0),
                    NewCount = case CostType of
                                   ?recruit_cost_type_gold ->
                                       Times + DayCount;
                                   _ ->
                                       DayCount
                               end,
                    NewRole2 = var:set_list_val(NewRole, day, ?var_day_holy_eqm_lottery_all_count, GroupId, NewCount),
                    push_base(NewRole2),
                    {ok, NewRole2};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]神装抽奖消耗有误Times:~w, Data:~w", [Role#role.name, Times, GroupData]),
            {false, ?T("神装抽奖有误，无法抽奖")}
    end.

%% @doc 计算召唤消耗
calc_gl(?recruit_type_once, ?recruit_cost_type_gold, GroupData) ->
    LossGold = maps:get(loss_gold_once, GroupData, 0),
    Gain = maps:get(gain_once, GroupData, []),
    Loss = case LossGold > 0 of
               true -> [{?assets_gold, LossGold}];
               _ -> []
           end,
    {Loss, Gain};
calc_gl(?recruit_type_ten, ?recruit_cost_type_gold, GroupData) ->
    LossGold = maps:get(loss_gold_ten, GroupData, 0),
    GainOnce = maps:get(gain_once, GroupData, []),
    Gain = [{ItemT, ValT * ?recruit_type_ten} || {ItemT, ValT} <- GainOnce],
    Loss = case LossGold > 0 of
               true -> [{?assets_gold, LossGold}];
               _ -> []
           end,
    {Loss, Gain};
calc_gl(?recruit_type_once, ?recruit_cost_type_item, GroupData) ->
    Loss = maps:get(loss_item_once, GroupData, []),
    Gain = maps:get(gain_once, GroupData, []),
    {Loss, Gain};
calc_gl(?recruit_type_ten, ?recruit_cost_type_item, GroupData) ->
    Loss = maps:get(loss_item_ten, GroupData, []),
    GainOnce = maps:get(gain_once, GroupData, []),
    Gain = [{ItemT, ValT * ?recruit_type_ten} || {ItemT, ValT} <- GainOnce],
    {Loss, Gain};
calc_gl(_Times, _CostType, _Data) ->
    {[], []}.

%% @doc 免费单抽
draw_by_free(Role, Data = #{group_id := GroupId}, Times, CostType, UsedFreeTimes) ->
    case draw_process(Role, Data, CostType, Times, []) of
        {ok, DrawRole} ->
            NewRole = var:set_var(DrawRole, day, ?var_day_holy_eqm_lottery_free_count, UsedFreeTimes + 1),
            log:save(join, {NewRole, ?LS("产出类玩法"), util:fbin(?LS("免费~w库神装抽奖"), [GroupId])}),
            push_base(NewRole),
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 召唤传闻
-spec broadcast(#role{}, Msg :: binary()) -> ok.
broadcast(_Role, Msg) ->
    notice:broadcast(rumor, Msg),
    ok.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 召唤过程
draw_process(Role = #role{name = RName, link = #link{conn_pid = ConnPid}}, GroupData = #{name := Name, group_id := GroupId}, CostType, Times, GL) ->
    Stats = stats(GroupId, Role),
    AllDrawTimes = calc_all_draw_times(Role),
    DrawTimes = maps:get(draw_times, Stats, 0),
    TenTimes = maps:get(ten_count, Stats, 0), % 已经十连抽的次数
    Args = #{stats => Stats, draw_type => Times, all_draw_times => AllDrawTimes, old_draw_times => DrawTimes, old_ten_count => TenTimes},
    case role_gain:do(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
        {ok, LossRole, _} ->
            case do_draw_process(LossRole, GroupData, Times, Args) of
                {ok, Rewards, NewArgs} ->
                    RewardArgs = split_rewards(Rewards, LossRole, #{}),
                    Items = maps:get(items, RewardArgs, []),
                    Logs = maps:get(logs, RewardArgs, []),
                    Gains = format:val_to_gain(Items, holy_eqm_lottery),
%%                    ?DEBUG("[~ts]召唤获得[Times:~w, Rewards:~w, Stats:~w]", [LossRole#role.name, Times, RewardArgs, maps:get(stats, NewArgs)]),
                    case role_gain:do(LossRole, Gains, #gain_loss_opts{}) of
                        {ok, NRole, GainOpts = #gain_loss_opts{}} ->
                            CliItemsT = format:gain_to_cli_drop(GainOpts),
                            CliItems = [{ItemIdT, ItemBidT, ValT} || {ItemBidT, _, ValT, ItemIdT, _} <- CliItemsT],
                            NewLimitInfo = maps:get(limit_info, NewArgs),
                            NStats = maps:get(stats, NewArgs),
                            NewStats = case Times =:= ?recruit_type_ten of
                                           true -> NStats#{ten_count => TenTimes + 1};
                                           _ -> NStats
                                       end,
                            NewRole = update_stats(GroupId, NewStats, Items, NRole),
                            holy_eqm_lottery_mgr:save(NewLimitInfo),
                            AddLogs = [{RName, IdT, NumT}|| {IdT, NumT} <- Logs],
                            holy_eqm_lottery_mgr:info({add_log, ConnPid, GroupId, AddLogs}),
                            sys_conn:pack_send(25217, {GroupId, Times, CostType, CliItems}),
                            log:log_gain(GL ++ Gains, Role, NewRole, ?LS("神装抽奖"), util:fbin("神装抽奖[类型:~ts, 召唤获得:~w]", [Name, RewardArgs])),
                            NewRole1 = role_trigger:fire([#evt_holy_eqm_lottery{count = Times}], NewRole),
                            {ok, NewRole1};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        Err ->
                            ?ERR("[~ts]背包已满:~w", [LossRole#role.name, Err]),
                            {false, ?T("背包已满")}
                    end;
                {false, Msg} ->
                    {false, Msg}
            end;
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        Err ->
            ?ERR("[~ts]召唤消耗不足，无法进行召唤:~w", [Role#role.name, Err]),
            {false, ?T("召唤消耗不足，无法进行召唤")}
    end.

%% @doc 召唤抽取过程
do_draw_process(Role = #role{id = RoleId, m_recruit = #m_recruit{lucky_holy_eqm = AllLuckIds}}, GroupData = #{group_id := GroupId}, Times, Args) ->
    RandListT = holy_eqm_lottery_data:group_items(GroupId),
    LuckIds = list_util:keyfind(GroupId, AllLuckIds, []),
    RandList = add_lucky_pro(RandListT, LuckIds),
    LimitInfo = limit_info({RoleId, GroupId}),
    case draw_times(Role, Times, GroupData, RandList, Args#{limit_info => LimitInfo}) of
        {ok, NewArgs} ->
            Rewards = maps:get(rewards, NewArgs),
            {ok, Rewards, NewArgs};
        {false, Msg} ->
            {false, Msg}
    end.

add_lucky_pro(DoList, []) -> DoList;
add_lucky_pro(DoList, LuckyIds) ->
    AllLength = length(DoList),
    Fun = fun({_, LuckyGroupId}, Acc) ->
        AddProList = holy_eqm_lottery_data:get_lucky_items(LuckyGroupId),
        item_lib:merge(AddProList, Acc)
    end,
    AddProList = lists:foldl(Fun, [], LuckyIds),
    case [util:ceil(Weight * max(0, list_util:keyfind(BidT, AddProList, 0) - 1000) * 0.001) || #{bid := BidT, weight := Weight} <- DoList, lists:keymember(BidT, 1, AddProList)] of
        Temp = [_|_] when AllLength > length(Temp)->
            AllAddPro = lists:sum(Temp),
            DelPro = util:ceil(AllAddPro/(AllLength - length(Temp))),
            Fun2 = fun(Data = #{bid := BidT, weight := Weight}, Acc) ->
                case lists:keyfind(BidT, 1, AddProList) of
                    {BidT, AddPro} ->
                        NewData = Data#{weight => util:ceil(Weight * AddPro * 0.001)},
                        [NewData | Acc];
                    _ ->
                        NewData = Data#{weight => max(0, Weight - DelPro)},
                        [NewData | Acc]
                end
            end,
            lists:foldl(Fun2, [], DoList);
        _ ->
            DoList
    end.

%% @doc 次数循环
draw_times(Role, Times, GroupData, RandList, Args = #{stats := Stats, limit_info := LimitInfo, all_draw_times := AllDrawTimes}) when Times > 0 ->
    DrawTimes = maps:get(draw_times, Stats, 0),
    CurDrawTimes = DrawTimes + 1,
    Steps = [must_hit_ten, must_hit_once, must_not_in_m_times, hit_must_not_after_m_times, weight],
    case draw_steps(Steps, CurDrawTimes, GroupData, RandList, Role, Args#{all_draw_times => AllDrawTimes + 1}) of
        {ok, NewArgs} ->
            NStats = maps:get(stats, NewArgs),
            IsBaodi = maps:get(is_baodi, NewArgs, false),
            BaodiCount = maps:get(baodi_count, NStats, 0),
            NBaodiCount = if
                             IsBaodi -> 0;
                             true -> BaodiCount + 1
                         end,
            AwardDrawTimes = maps:get(award_draw_times, Stats, 0),
            NewAwardDrawTimes = AwardDrawTimes + 1,
            NewStats = NStats#{draw_times => CurDrawTimes, baodi_count => NBaodiCount, award_draw_times => NewAwardDrawTimes},
            DrawOut = maps:get(draw_out, NewArgs),
            NewLimitInfo = update_limit_info(DrawOut, CurDrawTimes, LimitInfo),
%%            ?DEBUG("[~ts] 召唤次数循环[CurTimes:~w, Times:~w, DrawOut:~w, Limit:~w]", [Role#role.name, CurDrawTimes, Times, DrawOut, maps:get(maps:get(id, maps:get(draw_out, NewArgs, #{}), 0), NewLimitInfo#recruit_limit.info, undefined)]),
            draw_times(Role, Times - 1, GroupData, RandList, NewArgs#{stats => NewStats, limit_info => NewLimitInfo, draw_out => #{}});
        {false, Msg} -> {false, Msg}
    end;
draw_times(_Role, _Times, _GroupData, _RandList, Args) -> {ok, Args}.

%% @doc 步骤循环
draw_steps([], _CurTimes, _GroupData, _RandList, _Role, Args) ->
    {ok, Args};
draw_steps([Step | T], CurTimes, GroupData, RandList, Role, Args) ->
    case draw_steps(Step, CurTimes, GroupData, RandList, Role, Args) of
        {ok, NewArgs = #{is_break := true}} ->  % 跳出步骤循环，返回到次数循环
            {ok, NewArgs#{is_break => false}};
        {ok, NewArgs} ->
            draw_steps(T, CurTimes, GroupData, RandList, Role, NewArgs);
        {ok, NewRandList, NewArgs} ->           % 继续步骤循环
            draw_steps(T, CurTimes, GroupData, NewRandList, Role, NewArgs);
        {false, Msg} ->
            {false, Msg}
    end;
draw_steps(must_hit_ten, CurTimes, #{group_id := GroupId}, _RandList, _Role, Args) -> % 十连必出指定
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    case DrawType =:= ?recruit_type_ten of
        true ->
            OldDrawTimes = maps:get(old_draw_times, Args, 0),
            OldTenCount = maps:get(old_ten_count, Args, 0),
            CurTenTimes = (OldTenCount * ?recruit_type_ten) + (CurTimes - OldDrawTimes),
            case holy_eqm_lottery_data:group_must({GroupId, DrawType, CurTenTimes}) of
                #{id := PtnBidL} ->    %% 若为10连抽必出，则为随机库ID
                    {PtnBid, _} = list_util:keyrand(PtnBidL, 2),
                    Rewards = maps:get(rewards, Args, []),
                    DrawOut = #{id => 0, class_id => 0, num => 1, is_log => ?true, bid => PtnBid},
                    {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}};
                _ ->
                    {ok, Args}
            end;
        _ ->
            {ok, Args}
    end;
draw_steps(must_hit_once, CurTimes, #{group_id := GroupId}, _RandList, _Role, Args) -> % 必出指定的神装
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    case DrawType =:= ?recruit_type_once of
        true ->
            case holy_eqm_lottery_data:group_must({GroupId, DrawType, CurTimes}) of
                #{id := Ids} ->
                    {ItemBid, _} = list_util:keyrand(Ids, 2),
                    Rewards = maps:get(rewards, Args, []),
                    DrawOut = #{id => 0, class_id => 0, num => 1, is_log => ?true, bid => ItemBid}, % 不计入限制信息，所以id设为0
                    NewRewards = [DrawOut | Rewards],
                    {ok, Args#{rewards => NewRewards, draw_out => DrawOut, is_break => true}};
                _ ->
                    {ok, Args}
            end;
         _ ->
             {ok, Args}
    end;
draw_steps(weight, CurTimes, GroupData = #{group_id := GroupId}, RandList, Role = #role{m_recruit = #m_recruit{lucky_holy_eqm = AllLuckIds}}, Args = #{stats := Stats, limit_info := #recruit_limit{info = LimitInfo}}) -> % 按权重抽取
    RandClassL = holy_eqm_lottery_data:rand_class(GroupId),
    GroupRandLT = holy_eqm_lottery_data:group_items(GroupId),
    LuckIds = list_util:keyfind(GroupId, AllLuckIds, []),
    GroupRandL = add_lucky_pro(GroupRandLT, LuckIds),
    Fun = fun({ClassId, _, N, _}) when N > 0 ->
            IdLimit = maps:get({class, ClassId}, LimitInfo, #{}),
            HitN = maps:get(last_hit_n, IdLimit, 0),
            N < CurTimes - HitN;
        (_) -> false
     end,
    RandClassL1 = lists:filter(Fun, RandClassL),
    EveryBaodiN = maps:get(every_baodi_n, GroupData, 0),
    BaodiCount = maps:get(baodi_count, Stats, 0),
    IsBaodi = EveryBaodiN =/= 0 andalso (BaodiCount + 1) >= EveryBaodiN,

    ClassId = case RandClassL1 of
        _ when IsBaodi ->  %% 触发了保底库
            BaodiRandClassL = holy_eqm_lottery_data:rand_baodi_class(GroupId),
            {ClassIdT, _} = util:rand_list(BaodiRandClassL, 2),
            ClassIdT;
        [_ | _] -> %% 若N次没有出，则必定击中的库
            {ClassIdT, _, _, _} = util:rand_list(RandClassL1),
            ClassIdT;
        _ ->
            Fun2 = fun({ClassId, _, _, N}) when N > 0 ->
                IdLimit = maps:get({class, ClassId}, LimitInfo, #{}),
                HitN = maps:get(last_hit_n, IdLimit, 0),
                N < CurTimes - HitN;
                (_) -> true
            end,
            RandClassL2 = lists:filter(Fun2, RandClassL),
            {ClassIdT, _, _, _} = util:rand_list(RandClassL2, 2),
            ClassIdT
    end,
    ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= ClassId],
    DoList = case ClassL of
                 [_ | _] -> ClassL;
                 _ -> [RandCfg || RandCfg = #{class_id := CfgClassId} <- GroupRandL, CfgClassId =:= ClassId]
             end,
    case maps_util:rand(DoList, weight) of
        Cfg = #{id := Id, num := Num, bid := Bid} ->
            IsNotice = maps:get(is_notice, Cfg, 0),
            IsLog = maps:get(is_log, Cfg, 0),
            Rewards = maps:get(rewards, Args, []),
            IdLimit0 = maps:get(Id, LimitInfo, #{}),
            HitN0 = maps:get(last_hit_n, IdLimit0, 0),
            IsFirst = util:if_true(HitN0 =:= 0, ?true, ?false),
            DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, is_notice => IsNotice, is_log => IsLog, is_first => IsFirst},
            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true, is_baodi => IsBaodi}};
        _ERR ->
            ?ERR("~ts 十连抽没有抽取内容:~w, ~w, ~w", [Role#role.name, [{Id, Weight, Bid, Num} || #{id := Id, bid := Bid, num := Num, weight := Weight} <- DoList], ClassId, _ERR]),
            {false, ?T("没有随机道具可以抽取")}
    end;
draw_steps(must_not_in_m_times, CurTimes, _GroupData, RandList, _Role, Args) -> % M次以内必不出
    NewRandList = [Cfg || Cfg = #{must_not_in_m_times := N} <- RandList, N =:= 0 orelse CurTimes > N],
    {ok, NewRandList, Args};
draw_steps(hit_must_not_after_m_times, CurTimes, _GroupData, RandList, _Role, Args = #{limit_info := #recruit_limit{info = LimitInfo}}) -> % 抽中后，M次以内必不出
    Fun = fun(#{id := Id, hit_must_not_after_m_times := N}) when N > 0 ->
                  IdLimit = maps:get(Id, LimitInfo, #{}),
                  HitN = maps:get(last_hit_n, IdLimit, 0),
                  N < CurTimes - HitN;
             (_) -> true
          end,
    NewRandList = lists:filter(Fun, RandList),
    {ok, NewRandList, Args};
draw_steps(Step, _CurTimes, GroupData, _RandList, Role, Args) ->
    ?ERR("[~ts]未知的召唤随机过程步骤[Step:~w][Data:~w][Args:~w]", [Role#role.name, Step, GroupData, Args]),
    {false, ?T("未知的随机步骤")}.

%% @doc 检查召唤条件
check_cond(Role = #role{lev = RLev, p_eqm = #package{free_cell = FreeCell}}, GroupId, Times, CostType) ->
    RestLength = length(FreeCell),
    case Times > RestLength of
        true ->
            {false, ?T("背包已满")};
        _ ->
            case Times =:= ?recruit_type_once orelse Times =:= ?recruit_type_ten of
                true ->
                    case role_misc:check_open_cond([{dungeon_heaven, holy_eqm_lottery_data:get_const(heaven_dun_condition)}], Role) of
                        true ->
                            WorldLev = world_lev:get_world_lev(),
                            case (RLev >= holy_eqm_lottery_data:get_const(player_lev_condition) andalso WorldLev >= holy_eqm_lottery_data:get_const(world_lev_condition))
                                orelse RLev >= holy_eqm_lottery_data:get_const(player_lev_second_condition) of
                                true ->
                                    DayCount = var:get_list_val(Role, day, ?var_day_holy_eqm_lottery_all_count, GroupId, 0),
                                    MaxCount = holy_eqm_lottery_data:get_day_limit_count(GroupId),
                                    case (DayCount + Times) > MaxCount of
                                        true when CostType == ?recruit_cost_type_gold ->
                                            {false, ?T("今日钻石召唤已达上限!")};
                                        %% _ when CostType == ?recruit_cost_type_item ->
                                        %%    {false, ?T("道具使用功能维护中，请稍后")};
                                        _ ->
                                            case holy_eqm_lottery_data:get_group(GroupId) of
                                                Data = #{open_cond := OpenCond} ->
                                                    case check_open(Role, GroupId) of
                                                        ?true ->
                                                            {ok, Data};
                                                        _ ->
                                                            {false, ?T("未满足条件")}
                                                    end;
%%                                                    case OpenCond =:= 0 orelse dungeon_heaven_lib:check_dun_finish(Role, OpenCond) of
%%                                                        true ->
%%                                                            {ok, Data};
%%                                                        false ->
%%                                                            {false, ?T("未通关指定关卡")}
%%                                                    end;
                                                _ ->
                                                    {false, ?T("未知的卡池")}
                                            end
                                    end;
                                _ ->
                                    {false, ?T("未满足条件")}
                            end;
                        {false, Msg} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("未知的抽奖次数")}
            end
    end.

%% @doc 指定卡池的随机过程信息
stats(GroupId, #role{m_recruit = #m_recruit{holy_eqm_lottery = List}}) ->
    case lists:keyfind(GroupId, #recruit_info.group_id, List) of
        #recruit_info{stats = Stats} -> Stats;
        _ ->                   % 使用的Key最好都在这里初始化
            #{
                draw_times => 0                  % 历史总召唤次数
                ,ten_count => 0                  % 历史十连抽次数，即十连抽一次，此变量加一次，而一次十连抽，会计入十次draw_times
                ,baodi_count => 0                % 保底必出次数
            }
    end.

%% @doc 更新指定卡池的随机过程信息
update_stats(GroupId, Stats, Reward, Role = #role{m_recruit = MRecruit = #m_recruit{holy_eqm_lottery = List, logs = Logs}}) ->
    NewLogs = lists:sublist(Reward ++ Logs, ?holy_eqm_lottery_max_log),
    case lists:keyfind(GroupId, #recruit_info.group_id, List) of
        Info = #recruit_info{} ->
            NewList = lists:keystore(GroupId, #recruit_info.group_id, List, Info#recruit_info{stats = Stats}),
            Role#role{m_recruit = MRecruit#m_recruit{holy_eqm_lottery = NewList, logs = NewLogs}};
        false ->
            Role#role{m_recruit = MRecruit#m_recruit{holy_eqm_lottery = [#recruit_info{group_id = GroupId, stats = Stats} | List], logs = NewLogs}}
    end.

%% @doc 召唤限制信息
limit_info(Key) ->
    case holy_eqm_lottery_mgr:lookup(Key) of
        {ok, Info = #recruit_limit{}} -> Info;
        _ ->                                    % 使用的Key最好都在这里初始化
            Info = #{
                last_hit_n => 0                 % 上次被抽中时，draw_times的次数
            },
            #recruit_limit{key = Key, info = Info}
    end.

%% @doc 更新限制信息
update_limit_info(#{id := Id, class_id := ClassId}, Times, LimitInfo = #recruit_limit{info = Info}) when Id > 0 ->
    IdLimit = maps:get(Id, Info, #{}),
    ClassLimit = maps:get({class, ClassId}, Info, #{}),
    NewInfo = Info#{Id => IdLimit#{last_hit_n => Times}, {class, ClassId} => ClassLimit#{last_hit_n => Times}},
    LimitInfo#recruit_limit{info = NewInfo};
update_limit_info(_DrawOut, _Times, LimitInfo) -> LimitInfo.

%% @doc 获取日志数据
get_log(_Role, 2, GroupId) ->
    #recruit_limit{info = Info} = holy_eqm_lottery_mgr:get_log(GroupId),
    Logs = maps:get(logs, Info, []),
    Logs;
get_log(#role{name = Name, m_recruit = #m_recruit{logs = List}}, _, _) ->
    [{Name, IdT, NumT} || {IdT, NumT} <- List].

%% 计算召唤总次数
calc_all_draw_times(Role) ->
    GroupIds = holy_eqm_lottery_data:group_list(),
    calc_all_draw_times(GroupIds, Role, 0).

calc_all_draw_times([], _Role, Acc) ->
    Acc;
calc_all_draw_times([GroupId|Other], Role, Acc) ->
    Stats = stats(GroupId, Role),
    DrawTime = maps:get(draw_times, Stats, 0),
    calc_all_draw_times(Other, Role, DrawTime + Acc).

%% @doc 拆分奖励
split_rewards([], _Role, Args) -> Args;
split_rewards([Cfg = #{bid := Bid, num := Num} | T], Role, Args) ->
    IsLog = maps:get(is_log, Cfg, 0),
    LogsL = maps:get(logs, Args, []),
    Items = maps:get(items, Args, []),
    NewItems = [{Bid, Num} | Items],
    NewLogsL = util:if_true(IsLog == ?true, [{Bid, Num} | LogsL], LogsL),
    split_rewards(T, Role, Args#{items => NewItems, logs => NewLogsL}).

%% GM命令测试概率
gm_test_refresh(Role, _GroupId, _Times, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role, GroupId, Times, Num, Result) ->
    GroupData = holy_eqm_lottery_data:get_group(GroupId),
    Stats = stats(GroupId, Role),
    AllDrawTimes = calc_all_draw_times(Role),
    Args = #{stats => Stats, draw_type => Times, all_draw_times => AllDrawTimes},
    Fun = fun(#{id := Bid, class_id := ClassId}, {BidL, ClassL}) ->
        {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
        {_, Num2} = list_util:keyfind(ClassId, 1, ClassL, {ClassId, 0}),
        NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
        NewClassL = lists:keystore(ClassId, 1, ClassL, {ClassId, Num2 + 1}),
        {NewBidL, NewClassL}
    end,
    case do_draw_process(Role, GroupData, Times, Args) of
        {ok, Rewards, NewArgs} ->
            NewResult = lists:foldl(Fun, Result, Rewards),
            NewLimitInfo = maps:get(limit_info, NewArgs),
            NewStats = maps:get(stats, NewArgs),
            UpdateRole = update_stats(GroupId, NewStats, [], Role),
            holy_eqm_lottery_mgr:save(NewLimitInfo),
            gm_test_refresh(UpdateRole, GroupId, Times, Num-1, NewResult);
        _ERR ->
            ?ERR("神装抽奖报错:~w", [_ERR]),
            {false, ?T("由于报错测试中断")}
    end.
