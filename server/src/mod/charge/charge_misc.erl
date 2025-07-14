%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 充值杂项
%%% <ol>
%%% <li>首充礼包</li>
%%% <li>三倍返利</li>
%%% </ol>
%%% @end
%%% Created : 25 Jul 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(charge_misc).

%% API
-export([
         handle/1
         , zero_flush/1
         , fire_9377_vip/2
         , first_gift/1
         , take_first_gift/2
         , choose_first_gift/2
         , push_first_gift/1
         , is_charge/1
         , triple_rebate/1
         , has_triple_rebate/1
         , use_triple_rebate/1
         , info_triple_rebate/1
         , do_ref_time/1
         , charge_sum/1
         , fire_day_gift/2
         , push_day_gift/1
         , fire_loop_gift/2
         , fire_loop_gift_zero/2
         , push_loop_gift/2
         , is_show_week_gift/1
         , fire_week_gift/2
         , refresh_loop/2
         , push_day_gift_ext/1
         , get_day_gift_ext/1
         , fire_day_first_charge/2
         , push_day_first_charge/1
         , get_day_first_charge/1
         , skin_mall_buy/2
         , push_day_gift_open/1
         , is_charge_loop_gift/2
         , is_charge_day_gift/2
         , check_charge/2
         , merge_flush/1
]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("charge.hrl").
-include("gain.hrl").
-include("activity.hrl").
-include("partner.hrl").
-include("var.hrl").
-include("log.hrl").
-include("item.hrl").
-include("combat.hrl").
-include("assets.hrl").
-include("timer.hrl").
-include("trigger.hrl").
-include("vip.hrl").
-include("role_misc.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================

-export([gm_reward/2]).

%% @doc 获取首充礼包
-spec gm_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
gm_reward(Role = #role{m_charge = MCharge = #m_charge{first_gift = FirstGift}}, Id) ->
    NewFirstGift = lists:keystore(Id, 1, FirstGift, {Id, ?charge_first_gift_gain}),
    NRole = Role#role{m_charge = MCharge#m_charge{first_gift = NewFirstGift}},
    case take_first_gift(NRole, Id) of
        {ok, _Msg, NewRole} ->
            {ok, NewRole};
         {false, Msg} ->
            {false, Msg}
    end.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 充值杂项处理
-spec handle(#role{}) -> {ok, #role{}}.
handle(#role{platform = <<"verifyios">>}) ->
    ok;
handle(Role = #role{account = Accout, platform = PlatForm, reg_channel = RegChannel, m_charge = #m_charge{day_first_gift = {_, Acc}}}) ->
    AllCharge = charge_sum(Role),
    DayCharge = Acc/10,
%%    Flag = ip_mgr:is_white_acc(Accout),
    case (PlatForm =:= <<"9377">> orelse PlatForm =:= <<"9377ios">>) andalso (AllCharge >= 3000 orelse DayCharge >= 2000) of   %% 9377平台包满足条件的开启VIP图标
        true ->
            activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
        _ ->
            skip
    end,
%%    ChannelList = [<<"66_1">>,<<"65_1">>,<<"51_1">>,<<"53_1">>,<<"52_1">>,<<"64_1">>,<<"64_2">>, <<"69_1">>,<<"70_1">>,<<"55_1">>,<<"71_1">>,<<"58_1">>,<<"56_1">>,<<"54_1">>],
    case (PlatForm =:= <<"symlf">>) andalso AllCharge >= 10000 of   %% 诗悦平台包满足条件的开启VIP图标
        true ->
            case RegChannel of
                <<"16_", _/binary>> ->
                    activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
                <<"47_", _/binary>> ->
                    activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
                <<"syios_", _/binary>> ->
                    activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
                _ ->
                    skip
            end;
        _ ->
            skip
    end,
    case PlatForm =:= <<"icebird">> andalso AllCharge >= 3000 of   %% 冰鸟平台包满足条件的开启VIP图标
        true ->
            activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
        _ ->
            skip
    end,
    Role1 = do_ver(Role),
    {_, NRole} = do_ref_time(Role1),
    open_first_gift_ico(NRole),
    open_day_first_gift_ico(NRole),
    {ok, NewRole} = set_timer(NRole),
    {ok, NewRole}.

%% 零点更新，让第二天首充礼包可领取
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_charge = MCharge = #m_charge{day_gift = DayGift, first_gift = FirstGift, day_first_gift = DayFirstGift, first_gift_ver = Ver}}) ->
    Fun = fun({Id, ?charge_first_gift_take}, {Rewards, NList}) ->
        case day_first_gift_award(Id, Ver) of
            Reward = [_ | _] ->
                {Reward ++ Rewards, lists:keystore(Id, 1, NList, {Id, ?charge_first_gift_gain})};
            Err ->
                ?ERR("[~ts]无法获得首充礼包奖励:~w", [Role#role.name, Err]),
                {Rewards, NList}
        end;
        (_, Acc) ->  Acc
    end,
    {NRewards, NFirstGift} = lists:foldl(Fun, {[], FirstGift}, FirstGift),
    case NRewards of
        [] ->
            ok;
        _ ->
            {Assets, Items} = format:split_assets_items(NRewards),
            Mail = {?T("首充奖励补发"), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, ?T("首充奖励")}]), Assets, Items, ?mail_remark_first_gift},
            role:apply(async, Role#role.pid, {mail, send, [Mail]})
    end,
    NewFirstGift = update_status(NFirstGift, Ver),
    case DayFirstGift of
        {1, _} ->
            OpenDay = max(1, date:open_srv_day() - 1), %% 获取的是前一天的奖励
            {DayAssets, DayItems} = format:split_assets_items(charge_data:day_charge_reward(OpenDay)),
            DayMail = {?T("每日首充奖励补发"), color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, ?T("每日首充")}]), DayAssets, DayItems, ?mail_remark_first_gift},
            role:apply(async, Role#role.pid, {mail, send, [DayMail]});
        _ ->
            ok
    end,
    put(charge_reset_day_gift, DayGift),    %% 春节充值限购重置活动时，保存一份旧数据
    NRole = Role#role{m_charge = MCharge#m_charge{day_gift = [], first_gift = NewFirstGift, day_first_gift = {0, 0}}},
    push_first_gift(NRole),
    open_first_gift_ico(NRole),
    open_day_first_gift_ico(NRole),
    push_day_gift(NRole),
    %% role:set_ms_timer(push_day_gift_timer, util:rand(10, 60000), {?MODULE, push_day_gift, []}),
    push_day_gift_ext(NRole),
    {ok, NRole}.

fire_9377_vip(Role = #role{platform = PlatForm, reg_channel = RegChannel, account = Accout, m_charge = #m_charge{day_first_gift = {_, Acc}}}, #{money:=Money, currency_type := CurrencyType}) ->
    AllCharge = charge_sum(Role) + Money,
    DayCharge = Acc/10,
%%    Flag = ip_mgr:is_white_acc(Accout),
    case (PlatForm =:= <<"9377">> orelse PlatForm =:= <<"9377ios">>) andalso (AllCharge >= 3000 orelse DayCharge >= 2000) of   %% 9377平台包满足条件的开启VIP图标
        true ->
            activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
        _ ->
            skip
    end,
%%    ChannelList = [<<"66_1">>,<<"65_1">>,<<"51_1">>,<<"53_1">>,<<"52_1">>,<<"64_1">>,<<"64_2">>, <<"69_1">>,<<"70_1">>,<<"55_1">>,<<"71_1">>,<<"58_1">>,<<"56_1">>,<<"54_1">>],
    case (PlatForm =:= <<"symlf">>) andalso AllCharge >= 10000 of   %% 诗悦平台包满足条件的开启VIP图标
        true ->
            case RegChannel of
                <<"16_", _/binary>> ->
                    activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
                <<"47_", _/binary>> ->
                    activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
                <<"syios_", _/binary>> ->
                    activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
                _ ->
                    skip
            end;
        _ ->
            skip
    end,
    case PlatForm =:= <<"icebird">> andalso AllCharge >= 3000 of   %% 冰鸟平台包满足条件的开启VIP图标
        true ->
            activity_self:set_activity(?activity_icon_9377_vip, ?activity_status_start, []);
        _ ->
            skip
    end,
    {ok, Role}.

%% @doc 激活首充礼包
-spec first_gift(#role{}) -> #role{}.
first_gift(Role = #role{assets = #assets{vip_exp = VipExp}, m_charge = MCharge = #m_charge{first_gift = OldFirstGifts, first_gift_ver = Ver = 1, choose_first_gift_status = ChooseStatus}}) ->
    FistGiftList = charge_data:day_first_gift_list_new(),
    AddFistGiftList = [Id||Id <- FistGiftList, (not lists:keymember(Id, 1, OldFirstGifts)) andalso charge_data:get_need_exp_new(Id) =< VipExp],
    AddFirstGift = [{Id, ?charge_first_gift_def} ||Id <- AddFistGiftList],
    NewFirstGift = update_status(AddFirstGift, Ver) ++ OldFirstGifts,
    NewChooseStatus = util:if_true(VipExp >= ?first_charge_choosen_gold andalso ChooseStatus =:= ?charge_first_gift_def, ?charge_first_gift_take, ChooseStatus),
    NRole = Role#role{m_charge = MCharge#m_charge{first_gift = NewFirstGift, choose_first_gift_status = NewChooseStatus}},
    Fun2 = fun(Id) ->
        case lists:keyfind(Id, 1, NewFirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
           end,
    case lists:any(Fun2, FistGiftList) of
        true -> push_first_gift(NRole);
        _ -> ok
    end,
    NRole;
first_gift(Role = #role{assets = #assets{vip_exp = VipExp}, m_charge = MCharge = #m_charge{first_gift = OldFirstGifts, first_gift_ver = 2}}) ->  %% 旧版首充
    FistGiftList = charge_data:day_first_gift_list(),
    AddFistGiftList = [Id||Id <- FistGiftList, (not lists:keymember(Id, 1, OldFirstGifts)) andalso charge_data:get_need_exp(Id) =< VipExp],
    AddFirstGift = [{Id, ?charge_first_gift_def} ||Id <- AddFistGiftList],
    NewFirstGift = update_status(AddFirstGift, 2) ++ OldFirstGifts,
    NRole = Role#role{m_charge = MCharge#m_charge{first_gift = NewFirstGift}},
    Fun2 = fun(Id) ->
        case lists:keyfind(Id, 1, NewFirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
           end,
    case lists:any(Fun2, FistGiftList) of
        true -> push_first_gift(NRole);
        _ -> ok
    end,
    NRole;
first_gift(Role = #role{assets = #assets{vip_exp = VipExp}, m_charge = MCharge = #m_charge{first_gift = OldFirstGifts, first_gift_ver = 3}}) ->  %% 旧版首充
    FistGiftList = charge_data:day_first_gift_list2(),
    AddFistGiftList = [Id||Id <- FistGiftList, (not lists:keymember(Id, 1, OldFirstGifts)) andalso charge_data:get_need_exp2(Id) =< VipExp],
    AddFirstGift = [{Id, ?charge_first_gift_def} ||Id <- AddFistGiftList],
    NewFirstGift = update_status(AddFirstGift, 3) ++ OldFirstGifts,
    NRole = Role#role{m_charge = MCharge#m_charge{first_gift = NewFirstGift}},
    Fun2 = fun(Id) ->
        case lists:keyfind(Id, 1, NewFirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
           end,
    case lists:any(Fun2, FistGiftList) of
        true -> push_first_gift(NRole);
        _ -> ok
    end,
    NRole;
first_gift(Role = #role{assets = #assets{vip_exp = VipExp}, m_charge = MCharge = #m_charge{first_gift = OldFirstGifts}}) ->  %% 旧版首充
    FistGiftList = charge_data:day_first_gift_list4(),
    AddFistGiftList = [Id||Id <- FistGiftList, (not lists:keymember(Id, 1, OldFirstGifts)) andalso charge_data:get_need_exp4(Id) =< VipExp],
    AddFirstGift = [{Id, ?charge_first_gift_def} ||Id <- AddFistGiftList],
    NewFirstGift = update_status(AddFirstGift, 4) ++ OldFirstGifts,
    NRole = Role#role{m_charge = MCharge#m_charge{first_gift = NewFirstGift}},
    Fun2 = fun(Id) ->
        case lists:keyfind(Id, 1, NewFirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
           end,
    case lists:any(Fun2, FistGiftList) of
        true -> push_first_gift(NRole);
        _ -> ok
    end,
    NRole;
first_gift(Role) ->
    Role.

%% 过一天更新
update_status(FirstList, Ver) ->
    NFirstList = lists:keysort(1, FirstList),
    Fun = fun({Id, ?charge_first_gift_def}, {EndStatus, Acc}) ->
            FId = get_first_gift_fid(Id, Ver),
            case list_util:keyfind(FId, EndStatus, ?false) of
                ?false ->
                    NewAcc = lists:keyreplace(Id, 1, Acc, {Id, ?charge_first_gift_take}),
                    {lists:keystore(FId, 1, EndStatus, {FId, ?true}), NewAcc};
                _ ->
                    {EndStatus, Acc}
            end;
            (_, Acc) -> Acc
        end,
    {_, NewFirstList} = lists:foldl(Fun, {[], NFirstList}, NFirstList),
    NewFirstList.

%% @doc 推送首充状态
-spec push_first_gift(#role{}) -> ok.
push_first_gift(Role = #role{m_charge = #m_charge{first_gift = FirstGift, choose_first_gift_status = ChooseStatus, first_gift_ver = 1}}) ->
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, Status} ->
                [{Id, Status} |Acc];
            _ ->
                [{Id, ?charge_first_gift_def} | Acc]
        end
          end,
    FistGiftList = charge_data:day_first_gift_list_new(),
    CliInfo = list_util:keysort(1, lists:foldl(Fun, [], FistGiftList)),
    ChooseId = var:get_var(Role, other, ?var_other_first_gift_change, 0),
    role:pack_send(Role, 21012, {ChooseStatus, ChooseId, CliInfo}),
    ok;
push_first_gift(Role = #role{m_charge = #m_charge{first_gift = FirstGift, first_gift_ver = 2}}) ->
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, Status} ->
                [{Id, Status} |Acc];
            _ ->
                [{Id, ?charge_first_gift_def} | Acc]
        end
          end,
    EndTime = var:get_var(Role, other, ?var_first_gift_ref_time, 0),
    FistGiftList = charge_data:day_first_gift_list(),
    CliInfo = list_util:keysort(1, lists:foldl(Fun, [], FistGiftList)),
    role:pack_send(Role, 21000, {EndTime, CliInfo}),
    ok;
push_first_gift(Role = #role{m_charge = #m_charge{first_gift = FirstGift, first_gift_ver = 3}}) ->
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, Status} ->
                [{Id, Status} |Acc];
            _ ->
                [{Id, ?charge_first_gift_def} | Acc]
        end
          end,
    EndTime = var:get_var(Role, other, ?var_first_gift_ref_time, 0),
    FistGiftList = charge_data:day_first_gift_list2(),
    CliInfo = list_util:keysort(1, lists:foldl(Fun, [], FistGiftList)),
    role:pack_send(Role, 21030, {EndTime, CliInfo}),
    ok;
push_first_gift(Role = #role{m_charge = #m_charge{first_gift = FirstGift}}) ->
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, Status} ->
                [{Id, Status} |Acc];
            _ ->
                [{Id, ?charge_first_gift_def} | Acc]
        end
          end,
    EndTime = var:get_var(Role, other, ?var_first_gift_ref_time, 0),
    FistGiftList = charge_data:day_first_gift_list4(),
    CliInfo = list_util:keysort(1, lists:foldl(Fun, [], FistGiftList)),
    role:pack_send(Role, 21032, {EndTime, CliInfo}),
    ok.

%% @doc 领取首充礼包
-spec take_first_gift(#role{}, pos_integer()) -> {ok, binary(), #role{}} | {false, binary()}.
take_first_gift(Role = #role{m_charge = MCharge = #m_charge{first_gift = FirstGift, first_gift_ver = Ver}}, Id) ->
    case lists:keyfind(Id, 1, FirstGift) of
        {_, ?charge_first_gift_gain} ->
            {false, ?T("您已领取首充礼包")};
        {_, ?charge_first_gift_take} ->
            case day_first_gift_award(Id, Ver) of
                Rewards = [_ | _] ->
                    Gains = format:val_to_gain(Rewards, make_charge_first_gift),
                    NewFirstGift = lists:keystore(Id, 1, FirstGift, {Id, ?charge_first_gift_gain}),
                    Role1 = Role#role{m_charge = MCharge#m_charge{first_gift = NewFirstGift}},
                    case role_gain:do_notice(Role1, Gains) of
                        {ok, NewRole} ->
                            Ls = get_ls(Id, Ver),
                            log:log_gain(Gains, Role, NewRole, Ls, util:fbin("首充礼包~w", [Id])),
                            push_first_gift(NewRole),
                            open_first_gift_ico(NewRole),
                            case (Id =:= 1 andalso Ver =:= 2) orelse (Id =:= 1 andalso Ver =:= 3) orelse (Id =:= 1 andalso Ver =:= 4) orelse (Id =:= 4 andalso Ver =:= 4) of    %% 哪个首充ID会发传闻
                                true ->
                                    broadcast_first_gift(NewRole, Rewards, Gains);
                                _ ->
                                    ok
                            end,
                            {ok, <<>>, NewRole};
                        _ ->
                            {false, ?T("背包已满，无法获取礼包")}
                    end;
                Err ->
                    ?ERR("[~ts]无法获得首充礼包奖励:~w", [Role#role.name, Err]),
                    {false, ?T("无法领取礼包")}
            end;
        _ ->
            {false, ?T("请明天再来领取哟")}
    end.

%% 自选英雄
-spec choose_first_gift(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
choose_first_gift(Role = #role{m_charge = MCharge = #m_charge{first_gift_ver = 1, choose_first_gift_status = ?charge_first_gift_take}}, Id) ->
    case lists:keyfind(Id, 1, charge_data:get_const(first_charge_new)) of
        {_, ItemId} ->
            GL = format:val_to_gain([{ItemId, 1}], make_charge_first_gift),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    Role2 = Role1#role{m_charge = MCharge#m_charge{choose_first_gift_status = ?charge_first_gift_gain}},
                    NRole = var:set_var(Role2, other, ?var_other_first_gift_change, Id),
                    log:log_gain(GL, Role, NRole, ?LS("运营活动_首充自选英雄"), util:fbin("自选ID~w", [Id])),
                    push_first_gift(NRole),
                    open_first_gift_ico(NRole),
                    broadcast_first_gift(NRole, [{ItemId, 1}], GL),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("选择英雄不存在")}
    end;
choose_first_gift(#role{m_charge = #m_charge{first_gift_ver = 1, choose_first_gift_status = ?charge_first_gift_gain}}, _Id) ->
    {false, ?T("已领取该奖励")};
choose_first_gift(_, _Id) ->
    {false, ?T("未达到可领取条件哟")}.

get_ls(Id, 0) ->
    case get_first_gift_fid(Id, 0) of
        2 ->
            ?LS("运营活动_首冲礼包_超值累充");
        _ ->
            ?LS("运营活动_首冲礼包_首冲豪礼")
    end;
get_ls(Id, 1) ->
    case get_first_gift_fid(Id, 1) of
        2 ->
            ?LS("运营活动_新首冲礼包_超值累充");
        _ ->
            ?LS("运营活动_新首冲礼包_首冲豪礼")
    end;
get_ls(Id, 2) ->
    case get_first_gift_fid(Id, 2) of
        2 ->
            ?LS("运营活动_耶梦首冲礼包_超值累充");
        _ ->
            ?LS("运营活动_耶梦首冲礼包_首冲豪礼")
    end;
get_ls(Id, 3) ->
    case get_first_gift_fid(Id, 3) of
        2 ->
            ?LS("运营活动_利维坦首冲礼包_超值累充");
        _ ->
            ?LS("运营活动_利维坦首冲礼包_首冲豪礼")
    end;
get_ls(Id, Ver) ->
    case get_first_gift_fid(Id, Ver) of
        2 ->
            ?LS("运营活动_耶梦利维坦首冲礼包_超值累充");
        _ ->
            ?LS("运营活动_耶梦利维坦首冲礼包_首冲豪礼")
    end.

%% @doc 是否充值过
-spec is_charge(#role{}) -> boolean().
is_charge(#role{m_charge = #m_charge{charge_list = ChargeList, merge_charge_list = MergeChargeList, reset_charge_list = ResetChargeList}}) ->
    Fun = fun({PackId, _N}) ->
                  case charge_data:get(PackId) of
                      #charge_data{val = Val} when Val > 0 ->
                          true;
                      _ -> false
                  end
          end,
    lists:any(Fun, ChargeList ++ MergeChargeList ++ ResetChargeList);
is_charge(_Role) ->
    false.

%% @doc 激活三倍返利
-spec triple_rebate(#role{}) -> #role{}.
triple_rebate(Role = #role{m_charge = MCharge = #m_charge{triple_rebate_list = TripleRebateList}, assets = #assets{triple_rebate = TripleExp}}) ->
    List = charge_data:list_triple_rebate(),
    NewTripleRebateList = do_ref(Role, List, TripleRebateList, TripleExp, []),
    NewMCharge = MCharge#m_charge{triple_rebate_list = NewTripleRebateList},
    Role#role{m_charge = NewMCharge};
triple_rebate(Role) ->
    Role.

%% @doc 是否三倍返利
-spec has_triple_rebate(#role{}) -> boolean().
has_triple_rebate(#role{m_charge = #m_charge{triple_rebate_list = TripleRebateList}}) ->
    List = [ 1 || {_, ?charge_first_gift_take} <- TripleRebateList],
    case List of
        [] -> false;
        _ -> true
    end.

%% @doc 使用三倍返利机会
-spec use_triple_rebate(#role{}) -> {MinId :: integer(), #role{}} | false.
use_triple_rebate(Role = #role{m_charge = MCharge = #m_charge{triple_rebate_list = TripleRebateList}, name = Name}) ->
    List = [ Id || {Id, ?charge_first_gift_take} <- TripleRebateList],
    case List of
        [] ->
            ?ERR("[~ts]无三倍返利机会", [Name]),
            false;
        _ ->
            MinId = lists:min(List),
            NewTripleRebateList = lists:keyreplace(MinId, 1, TripleRebateList, {MinId, ?charge_first_gift_gain}),
            NewMCharge = MCharge#m_charge{triple_rebate_list = NewTripleRebateList},
            {MinId, Role#role{m_charge = NewMCharge}}
    end.

%% @doc 三倍返利信息
-spec info_triple_rebate(#role{}) -> {Count :: integer(), TripleRebateExp :: integer(), NextExp :: integer()}.
info_triple_rebate(#role{m_charge = #m_charge{triple_rebate_list = TripleRebateList}, assets = #assets{triple_rebate = TripleRebateExp}}) ->
    Count = length([ Id ||  {Id, ?triple_rebate_status_reward} <- TripleRebateList ]),
    List1 = charge_data:list_triple_rebate(),
    List2 = [ Id || {Id, Status } <- TripleRebateList, Status =/= ?triple_rebate_status_none ] ,
    RemindList = List1 -- List2,
    NextExp =
        case RemindList of
            [] ->
                0;
            _ ->
                MinId = lists:min(RemindList),
                charge_data:get_limit_triple(MinId)
        end,
    {Count, TripleRebateExp, NextExp}.

%% @doc 激活每日礼包
-spec fire_day_gift(#role{}, map()) -> {ok, #role{}}.
fire_day_gift(Role = #role{lev = Lev, m_charge = MCharge = #m_charge{day_gift = DayGift}, m_vip = #m_vip{lev = VipLev}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case charge_data:day_gift(PackageId) of
        {GiftId, LimitCount, LimitVip} ->
            {_, BuyCount} = list_util:keyfind(GiftId, 1, DayGift, {GiftId, 0}),
            if
                BuyCount < LimitCount andalso  VipLev >= LimitVip ->
                    Reward = charge_data:day_gift_reward({GiftId, Lev}),
                    GL = format:val_to_gain(Reward, charge_day_gift),
                    case role_gain:do_notice(Role, GL) of
                        {ok, NRole} ->
                            NewDayGift = lists:keystore(GiftId, 1, DayGift, {GiftId, BuyCount + 1}),
                            NRole1 = NRole#role{m_charge = MCharge#m_charge{day_gift = NewDayGift}},
                            Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                            Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                            NewRole = role_trigger:fire(Evts, NRole1),
                            push_day_gift(NewRole),
                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_充值每日礼包"), util:fbin("礼包ID: ~w", [GiftId])),
                            {ok, NewRole};
                        _ ->
                            ?ERR("【~ts】玩家激活每日礼包领取【~w】时失败", [Role#role.name, GiftId]),
                            {ok, Role}
                    end;
                true ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("每日礼包无法领取，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 激活循环礼包
-spec fire_loop_gift(#role{}, map()) -> {ok, #role{}}.
fire_loop_gift(Role = #role{reg_time = RegTime, m_charge = MCharge = #m_charge{week_gift = WeekGift, month_gift = MonthGift}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money}) ->
    case misc_data:loop_gift(PackageId) of
        {GiftType, LimitCount} ->
            GiftList = util:if_true(GiftType =:= ?charge_gift_type_week, WeekGift, MonthGift),
            {_, BuyCount} = list_util:keyfind(PackageId, 1, GiftList, {PackageId, 0}),
            Now = date:unixtime(),
            RegDay = date:day_diff(RegTime, Now) + 1,
            Reward = misc_data:loop_gift_reward({PackageId, RegDay, Role#role.reg_time}),
            if
                Reward == [] ->
                    NewGiftList = lists:keystore(PackageId, 1, GiftList, {PackageId, BuyCount + 1}),
                    NRole = case GiftType =:= ?charge_gift_type_week of
                                 true -> Role#role{m_charge = MCharge#m_charge{week_gift = NewGiftList}};
                                 _ -> Role#role{m_charge = MCharge#m_charge{month_gift = NewGiftList}}
                             end,
                    push_loop_gift(NRole, GiftType),
                    ?ERR("【~ts】玩家激活循环礼包【~w】时失败，因为注册天数不对 ~w", [Role#role.name, PackageId, RegDay]),
                    {ok, NRole};
                BuyCount < LimitCount  ->
                    GL = format:val_to_gain(Reward, charge_loop_gift),
                    case role_gain:do_notice(Role, GL) of
                        {ok, NRole} ->
                            NewGiftList = lists:keystore(PackageId, 1, GiftList, {PackageId, BuyCount + 1}),
                            NRole1 = case GiftType =:= ?charge_gift_type_week of
                                          true -> NRole#role{m_charge = MCharge#m_charge{week_gift = NewGiftList}};
                                          _ -> NRole#role{m_charge = MCharge#m_charge{month_gift = NewGiftList}}
                                      end,
                            Evts = [],
                            NewRole = role_trigger:fire(Evts, NRole1),
                            push_loop_gift(NewRole, GiftType),
                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_充值循环礼包"), util:fbin("礼包ID: ~w, 注册天数： ~w", [PackageId, RegDay])),
                            {ok, NewRole};
                        _ ->
                            ?ERR("【~ts】玩家激活循环礼包领取【~w】时失败", [Role#role.name, PackageId]),
                            {ok, Role}
                    end;
                true ->
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("每日礼包无法领取，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 周月循环0元礼包购买
-spec fire_loop_gift_zero(#role{}, map()) -> {ok, #role{}}.
fire_loop_gift_zero(Role = #role{reg_time = RegTime, m_charge = MCharge = #m_charge{week_gift = WeekGift, month_gift = MonthGift}}, PackageId) ->
    case misc_data:loop_gift(PackageId) of
        {GiftType, LimitCount} ->
            GiftList = util:if_true(GiftType =:= ?charge_gift_type_week, WeekGift, MonthGift),
            {_, BuyCount} = list_util:keyfind(PackageId, 1, GiftList, {PackageId, 0}),
            Now = date:unixtime(),
            RegDay = date:day_diff(RegTime, Now) + 1,
            Reward = misc_data:loop_gift_reward({PackageId, RegDay, Role#role.reg_time}),
            case Reward of
                [_ | _] when BuyCount < LimitCount  ->
                    GL = format:val_to_gain(Reward, charge_loop_gift),
                    case role_gain:do_notice(Role, GL) of
                        {ok, NRole} ->
                            NewGiftList = lists:keystore(PackageId, 1, GiftList, {PackageId, BuyCount + 1}),
                            NRole1 = case GiftType =:= ?charge_gift_type_week of
                                         true -> NRole#role{m_charge = MCharge#m_charge{week_gift = NewGiftList}};
                                         _ -> NRole#role{m_charge = MCharge#m_charge{month_gift = NewGiftList}}
                                     end,
                            Evts = [],
                            NewRole = role_trigger:fire(Evts, NRole1),
                            charge_mall:push_point(NewRole),
                            push_loop_gift(NewRole, GiftType),
                            log:log_gain(GL, Role, NewRole, ?LS("运营活动_充值循环礼包"), util:fbin("礼包ID: ~w, 注册天数： ~w", [PackageId, RegDay])),
                            {ok, NewRole};
                        _ ->
                            ?ERR("【~ts】玩家激活循环礼包领取【~w】时失败", [Role#role.name, PackageId]),
                            {false, ?T("购买失败")}
                    end;
                _ ->
                    {false, ?T("该礼包已达购买次数上限")}
            end;
        _ ->
            {false, ?T("该礼包不可购买")}
    end.

%% @doc 每日首充额度
-spec fire_day_first_charge(#role{}, map()) -> {ok, #role{}}.
fire_day_first_charge(Role = #role{m_charge = MCharge = #m_charge{day_first_gift = {Status, Acc}}}, #{money:=Money, currency_type := CurrencyType}) ->
    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
    NewAcc = Acc + Gold,
    NewStatus = util:if_true(Status =:= 0 andalso NewAcc >= charge_data:get_const(day_charge_goal), 1, Status),
    NewRole = Role#role{m_charge = MCharge#m_charge{day_first_gift = {NewStatus, NewAcc}}},
    push_day_first_charge(NewRole),
    {ok, NewRole};
fire_day_first_charge(Role, _) -> {ok, Role}.

%% 推送当前
push_day_gift(#role{m_charge = #m_charge{day_gift = DayGift}}) ->
    sys_conn:pack_send(21006, {DayGift}),
    ok.

%% 推送当前
push_day_gift_open(NewVipLev) ->
    case charge_data:day_gift_open_id(NewVipLev) of
        L = [_|_] ->
            sys_conn:pack_send(21015, {L});
        _ -> ok
    end.

%% 推送当前
push_loop_gift(#role{reg_time = RegTime, m_charge = #m_charge{week_refresh = WeekRefresh, month_refresh = MonthRefresh, week_gift = WeekGift, month_gift = MonthGift}}, GiftType) ->
    RegDay = date:day_diff(RegTime, date:unixtime()) + 1,
    {Refresh, RewardType, GiftL} =
        case GiftType =:= ?charge_gift_type_week of
            true ->
                {WeekRefresh, RegDay, WeekGift};
            _ ->
                {MonthRefresh, RegDay, MonthGift}
        end,
    sys_conn:pack_send(21007, {GiftType, Refresh, RewardType, GiftL}),
    ok.

is_show_week_gift(Role) ->
    AllCharge = charge_misc:charge_sum(Role),
    case AllCharge >= charge_data:get_const(week_gift_charge_sum) of
        true ->
            sys_conn:pack_send(21021, {?true});
        _ ->
            sys_conn:pack_send(21021, {?false})
    end.

fire_week_gift(Role, #{money:=Money}) ->
    ChargeSum = charge_misc:charge_sum(Role) + Money,
    case ChargeSum >= charge_data:get_const(week_gift_charge_sum) of
        true ->
            sys_conn:pack_send(21021, {?true});
        _ ->
            skip
    end,
    {ok, Role}.

set_timer(Role = #role{misc = #role_misc{reg_zero_time = RegTime}, m_charge = MCharge = #m_charge{week_refresh = WeekRefresh, month_refresh = MonthRefresh}}) ->
    Now = date:unixtime(),
    NewWeekRefresh = util:if_true(WeekRefresh =:= 0, RegTime + ?day_s(7), WeekRefresh),
    NewMonthRefresh = util:if_true(MonthRefresh =:= 0, RegTime + ?day_s(30), MonthRefresh),
    Role1 = Role#role{m_charge = MCharge#m_charge{week_refresh = NewWeekRefresh, month_refresh = NewMonthRefresh}},
    Role2 = role_timer:set(#timer{id = {loop_gift_refresh, ?charge_gift_type_week}, timeout = max(1, NewWeekRefresh - Now) * 1000, m = ?MODULE, f = refresh_loop, a = [?charge_gift_type_week]}, Role1),
    Role3 = role_timer:set(#timer{id = {loop_gift_refresh, ?charge_gift_type_month}, timeout = max(1, NewMonthRefresh - Now) * 1000, m = ?MODULE, f = refresh_loop, a = [?charge_gift_type_month]}, Role2),
    {ok, Role3}.

%% 刷新循环礼包状态
-spec refresh_loop(#role{}, pos_integer()) -> {ok, #role{}}.
refresh_loop(Role = #role{id = RoleId, misc = #role_misc{reg_zero_time = RegTime}, m_charge = MCharge = #m_charge{week_gift = WeekGift, week_refresh = WeekRefresh}}, ?charge_gift_type_week) ->
    Now = date:unixtime(),
    case Now >= WeekRefresh of
        true ->
            RegDay = date:day_diff(RegTime, Now) + 1,
            NowWeek = (RegDay - 1) div 7 + 1,
            NewWeekRefresh = RegTime + ?week_s(NowWeek),
            case NowWeek == 2 andalso lists:keymember(407, 1, WeekGift) andalso misc_data:loop_gift_reward({407, 7, Role#role.reg_time}) == [] of %% 2019/9/4 407礼包本应该在注册第2周才开放出来，但因显示问题却有人提前买了，这时刷新假如是第二期，则仍然对407礼包进行限购
                true ->
                    NRole = Role#role{m_charge = MCharge#m_charge{week_gift = [{407, 1}], week_refresh = NewWeekRefresh}},
                    set_timer(NRole);
                _ ->
                    RoleList = [{895, <<"9377ios_27">>}, {2266, <<"9377ios_19">>},
                        {2173, <<"9377ios_14">>}, {2241, <<"symix_455">>},
                        {1117, <<"symix2_341">>}, {398, <<"symlf_1601">>},
                        {2291, <<"symlf_1581">>}, {3814, <<"symlf_1569">>},
                        {942, <<"symlf_1553">>}, {3730, <<"symlf_1547">>},
                        {2821, <<"symlf_1541">>}, {1260, <<"symlf_1535">>}, {934, <<"symlf_1529">>}, {3264, <<"dev_1">>}],  %% 这堆ID特殊处理，也是直接不刷新
                    case NowWeek == 2 andalso lists:member(RoleId, RoleList) andalso misc_data:loop_gift_reward({407, 7, Role#role.reg_time}) == [] of
                        true ->
                            NRole = Role#role{m_charge = MCharge#m_charge{week_gift = [{407, 1}], week_refresh = NewWeekRefresh}},
                            set_timer(NRole);
                        _ ->
                            NRole = Role#role{m_charge = MCharge#m_charge{week_gift = [], week_refresh = NewWeekRefresh}},
                            set_timer(NRole)
                    end
            end;
        _ -> ok
    end;
refresh_loop(Role = #role{misc = #role_misc{reg_zero_time = RegTime}, m_charge = MCharge = #m_charge{month_refresh = MonthRefresh}}, ?charge_gift_type_month) ->
    Now = date:unixtime(),
    case Now >= MonthRefresh of
        true ->
            RegDay = date:day_diff(RegTime, Now) + 1,
            NowMonth = (RegDay - 1) div 30 + 1,
            NewMonthRefresh = RegTime + NowMonth * ?day_s(30),
            NRole = Role#role{m_charge = MCharge#m_charge{month_gift = [], month_refresh = NewMonthRefresh}},
            set_timer(NRole);
        _ -> ok
    end;
refresh_loop(_, _) -> ok.

%% 推送是否领取额外奖励
-spec push_day_gift_ext(#role{}) -> ok.
push_day_gift_ext(Role) ->
    IsGain = var:get_var(Role, day, ?var_day_day_gift_is_gain, 0),
    sys_conn:pack_send(21008, {IsGain}),
    ok.

%% 领取每日奖励
-spec get_day_gift_ext(#role{}) -> {false, bitstring()} | {ok, #role{}}.
get_day_gift_ext(Role) ->
    IsGain = var:get_var(Role, day, ?var_day_day_gift_is_gain, 0),
    case IsGain =:= 1 of
        true -> {false, ?T("今天已领取")};
        _ ->
            Reward = charge_data:get_const(day_gift_gift),
            GL = format:val_to_gain(Reward, day_gift_gift),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    NewRole = var:set_var(NRole, day, ?var_day_day_gift_is_gain, 1),
                    push_day_gift_ext(NewRole),
                    log:log_gain(GL, Role, NewRole, ?LS("每日礼"), ?T("每日礼领取")),
                    {ok, NewRole}
            end
    end.

%% 推送是否领取每日首充
-spec push_day_first_charge(#role{}) -> ok.
push_day_first_charge(#role{m_charge = #m_charge{day_first_gift = {Status, Acc}}}) ->
    sys_conn:pack_send(21010, {Status, Acc}),
    ok.

%% 领取每日首充奖励
-spec get_day_first_charge(#role{}) -> {false, bitstring()} | {ok, #role{}}.
get_day_first_charge(Role = #role{m_charge = MCharge = #m_charge{day_first_gift = {Status, Acc}}}) ->
    if
        Status =:= 0 -> {false, ?T("未达到领取条件")};
        Status =:= 2 -> {false, ?T("礼包已领取")};
        true ->
            OpenDay = date:open_srv_day(),
            Reward = charge_data:day_charge_reward(OpenDay),
            GL = format:val_to_gain(Reward, day_charge_reward),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    NewRole = NRole#role{m_charge = MCharge#m_charge{day_first_gift = {2, Acc}}},
                    push_day_first_charge(NewRole),
                    open_day_first_gift_ico(NewRole),
                    log:log_gain(GL, Role, NewRole, ?LS("每日首充"), ?T("每日首充领取")),
                    {ok, NewRole}
            end

    end.

%% @doc 皮肤商城直购
-spec skin_mall_buy(#role{}, map()) -> {ok, #role{}}.
skin_mall_buy(Role = #role{lev = Lev, partner_bag = #partner_bag{partner_skins = Skins}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
%%    case Lev >= charge_mall_data:get_constant(skin_mall_lev) of
%%        true ->
            case charge_mall_data:get_item(PackageId) of
                {Reward, SkinId} ->
                    [{BaseId, _} | _] = lists:reverse(Reward),
                    {_, HasNum} = package:count(by_base_id, BaseId, Role#role.p_bag),
                    Flag = case lists:keyfind(SkinId, #partner_skin.id, Skins) of
                               #partner_skin{end_time = 0} ->
                                   true;
                               _ ->
                                   false
                           end,
                    if
                        HasNum =:= 0 andalso Flag =/= true  ->
                            GL = format:val_to_gain(Reward, skin_mall_buy),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole} ->
                                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                                    Evts = [#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold}],
                                    NewRole = role_trigger:fire(Evts, NRole),
                                    log:log_gain(GL, Role, NewRole, ?LS("皮肤直购"), util:fbin("礼包ID: ~w", [PackageId])),
                                    {ok, NewRole};
                                _ ->
                                    ?ERR("【~ts】玩家购买皮肤直购【~w】时失败", [Role#role.name, PackageId]),
                                    {ok, Role}
                            end;
                        true ->
                            {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                            log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("皮肤直购无法购买，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                            {ok, NRole}
                    end;
                _ ->
                    {ok, Role}
            end.
%%        _ ->
%%            {ok, Role}
%%    end.


%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 充值额度
charge_sum(#role{m_charge = #m_charge{charge_list = ChargeList, merge_charge_list = MergeChargeList, reset_charge_list = ResetChargeList}}) ->
    Fun = fun({PackId, N}, Acc) ->
        case charge_data:get(PackId) of
            #charge_data{val = Val} when is_integer(Val) andalso Val > 0 ->
                Acc + Val * N;
            _ -> Acc
        end
    end,
    lists:foldl(Fun, 0, ChargeList ++ MergeChargeList ++ ResetChargeList);
charge_sum(_Role) ->
    0.

%% @doc 首充礼包活动图标
open_first_gift_ico(#role{m_charge = #m_charge{first_gift = FirstGift, first_gift_ver = 0}}) when FirstGift =/= [] -> %% 防止0点登陆未做版本转换的时候，会冒出另一个图标来
    FistGiftList = charge_data:day_first_gift_list(),
    Fun = fun(Id) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
    end,
    case lists:any(Fun, FistGiftList) of
        true ->
            activity_self:set_activity(?activity_first_charge_gift, ?activity_status_start, []);
        _ ->
            activity_self:set_activity(?activity_first_charge_gift, ?activity_status_end, [])
    end,
    ok;
open_first_gift_ico(#role{m_charge = #m_charge{first_gift = FirstGift, choose_first_gift_status = ChooseStatus, first_gift_ver = 1}}) when FirstGift =/= [] -> %% 三选一的首充版本
    FistGiftList = charge_data:day_first_gift_list_new(),
    Fun = fun(Id) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
          end,
    case lists:any(Fun, FistGiftList) orelse ChooseStatus =/= ?charge_first_gift_gain of
        true ->
            activity_self:set_activity(?activity_first_charge_gift2, ?activity_status_start, []);
        _ ->
            activity_self:set_activity(?activity_first_charge_gift2, ?activity_status_end, [])
    end,
    ok;
open_first_gift_ico(#role{m_charge = #m_charge{first_gift = FirstGift, first_gift_ver = 2}}) ->
    FistGiftList = charge_data:day_first_gift_list(),
    Fun = fun(Id) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
          end,
    case lists:any(Fun, FistGiftList) of
        true ->
            activity_self:set_activity(?activity_icon_first_charge3, ?activity_status_start, []);
        _ ->
            activity_self:set_activity(?activity_icon_first_charge3, ?activity_status_end, [])
    end,
    ok;
open_first_gift_ico(#role{m_charge = #m_charge{first_gift = FirstGift, first_gift_ver = 3}}) ->
    FistGiftList = charge_data:day_first_gift_list2(),
    Fun = fun(Id) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
          end,
    case lists:any(Fun, FistGiftList) of
        true ->
            activity_self:set_activity(?activity_icon_first_charge4, ?activity_status_start, []);
        _ ->
            activity_self:set_activity(?activity_icon_first_charge4, ?activity_status_end, [])
    end,
    ok;
open_first_gift_ico(#role{m_charge = #m_charge{first_gift = FirstGift}}) ->
    FistGiftList = charge_data:day_first_gift_list4(),
    Fun = fun(Id) ->
        case lists:keyfind(Id, 1, FirstGift) of
            {_, ?charge_first_gift_gain} ->
                false;
            _ ->
                true
        end
          end,
    case lists:any(Fun, FistGiftList) of
        true ->
            activity_self:set_activity(?activity_icon_first_charge5, ?activity_status_start, []);
        _ ->
            activity_self:set_activity(?activity_icon_first_charge5, ?activity_status_end, [])
    end,
    ok.

%% 每日首充礼包活动图标
open_day_first_gift_ico(#role{m_charge = #m_charge{day_first_gift = DayFirstGift}}) ->
    case DayFirstGift of
        {2, _} ->
            activity_self:set_activity(?activity_day_charge, ?activity_status_end, []);
        _ ->
            activity_self:set_activity(?activity_day_charge, ?activity_status_start, [])
    end.

%% @doc 激活首充礼包传闻
broadcast_first_gift(#role{partner_bag = #partner_bag{partner_list = List}, name = Name, id = RoleId}, Rewards, _Gains) ->
    Fun = fun(Tuple) when is_tuple(Tuple) ->
                  BaseId = element(1, Tuple),
                  case item_data:get(BaseId) of
                      #item_base{effect = [{?item_effect_add_lev_partner, {PartnerBid, _, _}}]} ->
                          case lists:keyfind(PartnerBid, #partner.bid, List) of
                              Partner = #partner{} ->
                                  {true, Partner};
                              _Err ->
                                  BaseData = partner_data:get_base(PartnerBid),
                                  {true, BaseData}
                          end;
                      _ -> false
                  end;
             (Unknow) ->
                  ?ERR("[~ts]首充礼包配置有误:~w, Rewards:~w", [Name, Unknow, Rewards]),
                  false
          end,
    Msg =
        case lists:filtermap(Fun, Rewards) of
            [Partner = #partner{} | _] ->
                PtnMsg = color:format({partner, RoleId, Partner}),
                util:fbin(?T("~ts激活价值300元首充礼包，获得强力5星英雄~ts相伴，推图起飞啦！~ts"), [color:format({role, Name}), PtnMsg, color:format({href,{?click_type_first_charge, green, [], ?T("【我要充值】")}})]);
            [PartnerBaseData = #partner_base_data{} | _] ->
                PtnMsg = color:format({partner, PartnerBaseData}),
                util:fbin(?T("~ts激活价值300元首充礼包，获得强力5星英雄~ts相伴，推图起飞啦！~ts"), [color:format({role, Name}), PtnMsg, color:format({href,{?click_type_first_charge, green, [], ?T("【我要充值】")}})]);
            _ ->
                <<>>
        end,
    notice:broadcast(rumor_left_top, Msg),
    ok.

do_ref(_Role, [], _TiredCharge, _VipExp, L) ->
    L;
do_ref(Role, [Id|List], TripleRebateList, TripleExp, L) ->
    case lists:keyfind(Id, 1, TripleRebateList) of
        {Id, Status} when Status =/= ?triple_rebate_status_none  ->
            do_ref(Role, List, TripleRebateList, TripleExp, [{Id, Status}|L]);
        _ ->
            Limit = charge_data:get_limit_triple(Id),
            Status2 = util:if_true( Limit>TripleExp, ?triple_rebate_status_none, ?triple_rebate_status_reward ),
            case Status2 == ?triple_rebate_status_reward of
                true ->
                    #triple_rebate_data{mail_title = Title, mail_content = Content} = charge_data:get_triple_rebate(Id),
                    mail:send(Role, {Title, util:fbin(Content, []), [], [], Title}),
                    do_ref(Role, List, TripleRebateList, TripleExp, [{Id, Status2}|L]);
                _ ->
                    do_ref(Role, List, TripleRebateList, TripleExp, [{Id, Status2}|L])
            end
    end.

%% 合服清空三倍返利信息
merge_flush(Role = #role{m_charge = MCharge = #m_charge{charge_list = ChargeList, merge_charge_list = MergeChargeList}, assets = Assets}) ->
    NewMergeChargeList = list_util:mix_key_val(MergeChargeList, ChargeList),
    NewMCharge = MCharge#m_charge{triple_rebate_list = [], merge_charge_list = NewMergeChargeList, charge_list = []},
    NewAssets = Assets#assets{triple_rebate = 0},
    NewRole = Role#role{m_charge = NewMCharge, assets = NewAssets},
    {ok, NewRole}.

%% @doc 礼包倒计时
-spec do_ref_time(#role{}) -> {ok, #role{}}.
do_ref_time(Role) ->
    EndTime = var:get_var(Role, other, ?var_first_gift_ref_time, 0),
    Now = date:unixtime(),
    NextRefTime =
    case Now >= EndTime of
        true ->
            Now + ?hour_s(36);
        _ ->
            EndTime
    end,
    NRole = var:set_var(Role, other, ?var_first_gift_ref_time, NextRefTime),
    case NextRefTime =:= EndTime of
        false ->
            push_first_gift(NRole);
        _ ->
            skip
    end,
    Timeout = max(NextRefTime - Now, 1),
    Timer = #timer{id = first_gift_timer, timeout = Timeout * 1000, m = ?MODULE, f = do_ref_time},
    {ok, role_timer:set(Timer, NRole)}.

%% 首充版本转换
do_ver(Role = #role{m_charge = MCharge = #m_charge{first_gift = [], first_gift_ver = 0}}) ->  %% 当没有首充过时，转换为可自选英雄的首充版本--2
    OpenTime = sys_env:get(open_timestamp),
    FirstGiftVer = case OpenTime >= date:parse_time(charge_data:get_const(charge_time_newchange)) of
                       true ->
                           case OpenTime >= date:parse_time(charge_data:get_const(first_charge_ver4_time)) of
                               true ->
                                   ?first_charge_ver4;
                               _ ->
                                   ?first_charge_ver2
                           end;
                       _ ->
                           ?first_charge_ver
                   end,
    Role#role{m_charge = MCharge#m_charge{first_gift_ver = FirstGiftVer}};
do_ver(Role) ->
    Role.

day_first_gift_award(Id, 1) ->
    charge_data:day_first_gift_award_new(Id);
day_first_gift_award(Id, 2) ->
    charge_data:day_first_gift_award(Id);
day_first_gift_award(Id, 3) ->
    charge_data:day_first_gift_award2(Id);
day_first_gift_award(Id, _) ->
    charge_data:day_first_gift_award4(Id).

get_first_gift_fid(Id, 1) ->
    charge_data:gte_first_gift_fid_new(Id);
get_first_gift_fid(Id, 2) ->
    charge_data:gte_first_gift_fid(Id);
get_first_gift_fid(Id, 3) ->
    charge_data:gte_first_gift_fid2(Id);
get_first_gift_fid(Id, _) ->
    charge_data:gte_first_gift_fid4(Id).

%% 检查这个充值ID对应的礼包是否可购买,true为可以购买
-spec is_charge_loop_gift(#role{}, pos_integer()) -> boolean().
is_charge_loop_gift(Role = #role{m_charge = #m_charge{month_gift = MonthGift}}, ChargeId) ->
    case misc_data:loop_gift(ChargeId) of
        {GiftType, LimitCount} when GiftType =:= ?charge_gift_type_month ->
            {_, BuyCount} = list_util:keyfind(ChargeId, 1, MonthGift, {ChargeId, 0}),
            case BuyCount < LimitCount of
                true -> true;
                _ ->
                    push_loop_gift(Role, GiftType),
                    false
            end;
        _ -> true
    end.

-spec is_charge_day_gift(#role{}, pos_integer()) -> boolean().
is_charge_day_gift(Role = #role{m_charge = #m_charge{day_gift = DayGift}, m_vip = #m_vip{lev = VipLev}}, ChargeId) ->
    case charge_data:day_gift(ChargeId) of
        {GiftId, LimitCount, LimitVip} ->
            {_, BuyCount} = list_util:keyfind(GiftId, 1, DayGift, {GiftId, 0}),
            case BuyCount < LimitCount andalso VipLev >= LimitVip of
                true -> true;
                _ ->
                    push_day_gift(Role),
                    false
            end;
        _ -> true
    end.

%% 检查是否可充值
check_charge(Role, ChargeId) ->
    CheckList = [
        {privilege, is_charge_privilege, []}
        ,{charge_misc, is_charge_loop_gift, []}
        ,{charge_misc, is_charge_day_gift, []}
        ,{holiday_rule_charge, is_holiday_charge, []}
        ,{holiday_war_order, is_charge_war_order, []}
        ,{arena_elite_war_order, is_charge_arena_elite_war_order, []}
        ,{planes_war_order, is_charge_planes_war_order, []}
        ,{holiday_new_war_order, is_charge_new_war_order, []}
    ],
    do_check_charge(CheckList, Role, ChargeId).

%% 检查是否可充值
do_check_charge([], _Role, _ChargeId) ->
    true;
do_check_charge([{Mod, Fun, Args} | T], Role, ChargeId) ->
    case apply(Mod, Fun, [Role, ChargeId | Args]) of
        true -> do_check_charge(T, Role, ChargeId);
        _ -> false
    end.
