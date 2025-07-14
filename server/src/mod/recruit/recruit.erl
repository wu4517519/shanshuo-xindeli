%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 伙伴招募
%%% @end
%%% Created :  14 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(recruit).

%% API
-export([
         init/0
        ,login/1
        ,five_flush/1
        ,info/1
        ,draw/4
        ,broadcast/2
        ,shared_reward/1
        ,fire/1
        ,push_recruit_guide/1
        ,gm_test_refresh/5
        ,gm_set_time/4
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
-include("vip.hrl").

%%%===================================================================
%%% GM
%%%===================================================================
-export([gm_reset_group/2, gm_reset_time/1]).

%% @doc 重置召唤卡池
-spec gm_reset_group(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
gm_reset_group(Role = #role{m_recruit = MRecruit = #m_recruit{list = List}, id = RoleId}, GroupId) ->
    case recruit_data:get_group(GroupId) of
        Cfg when is_map(Cfg) ->
            NewList = lists:keydelete(GroupId, #recruit_info.group_id, List),
            recruit_mgr:delete({RoleId, GroupId}),
            {ok, Role#role{m_recruit = MRecruit#m_recruit{list = NewList}}};
        _ ->
            {false, "未知的卡池"}
    end.

gm_reset_time(Role = #role{m_recruit = MRecruit = #m_recruit{list = List}}) ->
    NewTime = date:unixtime() + ?minu_s(1),
    Fun = fun(Info = #recruit_info{group_id = GroupId, stats = Stats}, Acc) ->
            lists:keystore(GroupId, #recruit_info.group_id, Acc, Info#recruit_info{stats = Stats#{discount_endtine => NewTime}})
        end,
    NewList = lists:foldl(Fun, List, List),
    NewRole = Role#role{m_recruit = MRecruit#m_recruit{list = NewList}},
    {ok, Info} = recruit:info(NewRole),
    role:pack_send(NewRole, 23200, Info),
    {ok, NewRole}.

gm_set_time(Role, GroupId, DrawTimes, LastHitFiveStar) ->
    Stats = stats(GroupId, Role),
    NStats = Stats#{last_hit_five_star => LastHitFiveStar, draw_times => DrawTimes},
    NRole = update_stats(GroupId, NStats, Role),
    {ok, NRole}.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
init() -> #m_recruit{}.

%% @doc 登录
 -spec login(#role{}) -> #role{}.
login(Role) -> Role.

push_recruit_guide(Role) ->
    L = var:get_var(Role, acc, ?var_other_five_guidance, []),
    ?DEBUG("=召唤引导=~w", [L]),
    case lists:keyfind(?push_recruit, 1, L) of
        {_, PushId} ->
            ?DEBUG("=召唤引导=~w", [PushId]),
            role:pack_send(10955, {?push_recruit, PushId});
        _ -> ok
    end,
    ok.

%% @doc 设置免费召唤定时器
%% -spec set_free_timer(#role{}, integer() -> #role{}.
%% set_free_timer(Role = #role{m_recruit = #m_recruit{free_cd_end = EndTime}}, Now) ->
%%     Timeout = max(1, EndTime - Now) * 1000,
%%     Timer = #timer{id = recruit_free, timeout = Timeout, m = ?MODULE, f = set_free, a = []},
%%     role_timer:set(Timer, Role).

%% 激活卡库限时折扣
-spec fire(#role{}) -> #role{}.
fire(Role) -> Role.

%% @doc 5点重置
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role) -> set_free(Role).

%% @doc 召唤信息
-spec info(#role{}) -> {ok, Groups :: list(), CdEnd :: integer(), FreeTimes :: integer(), CoinTimes :: integer(), Share :: 1 | 0, DayShare :: 1 | 0}.
info(Role = #role{m_recruit = #m_recruit{}}) ->
    OpenDunList = recruit_data:dun_list(),
    Share = var:get_var(Role, other, ?var_other_recruit_share, ?false),
    DayShare = var:get_var(Role, five, ?var_day_five_recruit_share, ?false),
    FirstFlag = var:get_var(Role, other, ?var_other_must_five, 0),
    {MustFiveStarTime, NewRole} =
    case FirstFlag =:= 0 of
        true ->
            Role1 = var:set_var(Role, other, ?var_other_must_five, 1),
            HighTime = maps:get(draw_times, stats(300, Role1), 0),
            case HighTime > 0 of
                true ->
                    Role2 = var:set_var(Role1, other, ?var_other_must_five_star_time, 0),
                    {0, Role2};
                _ ->
                    {var:get_var(Role1, other, ?var_other_must_five_star_time, 10), Role1}
            end;
        _ ->
            {var:get_var(Role, other, ?var_other_must_five_star_time, 10), Role}
    end,
    
    List = open_list(OpenDunList, NewRole, []),
    {ok, {List, Share, DayShare, MustFiveStarTime}, NewRole}.

%% @doc 召唤
-spec draw(#role{}, integer(), integer(), integer()) -> {ok, #role{}} | {false, binary()}.
draw(Role, GroupId, Times, CostType) ->
    case check_cond(Role, GroupId, Times, CostType) of
        {ok, Data} ->
            do_draw(Role, Data, Times, CostType);
        {false, Msg} ->
            {false, Msg}
    end.
do_draw(Role, GroupData = #{group_id := GroupId}, Times = ?recruit_type_once, ?recruit_cost_type_free) -> % 免费单抽
    FreeTimesL = var:get_var(Role, five, ?var_day_five_recruit_used_free_times, []),
    case lists:member(GroupId, ?recruit_const_free_group_id) of
        true ->
            case lists:keyfind(GroupId, 1, FreeTimesL) of
                false ->
                    draw_by_free(Role, GroupData, Times, FreeTimesL);
                _ -> {false, ?T("今日免费次数已用完")}
            end;
        _ ->
            {false, ?T("该卡库不能免费召唤")}
    end;
do_draw(Role, GroupData = #{group_id := GroupId}, Times, CostType) ->
    {LossItems, GainItems} = calc_gl(Times, CostType, GroupData),
    Loss = format:val_to_loss(LossItems, del_recruit),
    case Loss of
        [_ | _] ->
            Gains = format:val_to_gain(GainItems, make_recruit),
            GL = Loss ++ Gains,
            case draw_process(Role, GroupData, Times, CostType, GL) of
                {ok, NewRole} ->
                    NewRole1 = case GroupId of
                                   100 ->
                                       role_trigger:fire([#evt_normal_recruit{count = Times}], NewRole);
                                   300 ->
                                       {ok, Role1} = holiday_lucky_dog_lib:fire(NewRole, evt_high_recruit, Times),
                                       role_trigger:fire([#evt_high_recruit{count = Times}], Role1);
                                   _ ->
                                       NewRole
                               end,
                    LogMsg = get_log_msg(GroupId, ?recruit_cost_type_gold, Times),
                    log:save(join, {NewRole1, ?LS("产出类玩法"), LogMsg}),
                    NewRole2 = do_fire_award(NewRole1, CostType, Times, GroupId),
                    {ok, NewRole2};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]召唤消耗有误Times:~w, CostType:~w, Data:~w", [Role#role.name, Times, CostType, GroupData]),
            {false, ?T("召唤消耗有误，无法召唤")}
    end.

do_fire_award(Role, ?recruit_cost_type_gold, Count, GroupId) ->
    recruit_award:fire(Role, GroupId, Count);
do_fire_award(Role, _, _, _) ->
    Role.

%% @doc 召唤传闻
-spec broadcast(#role{}, Msg :: binary()) -> ok.
broadcast(_Role, Msg) ->
    notice:broadcast(rumor_left_top, Msg),
    ok.

%% @doc 领取分享奖励
-spec shared_reward(#role{}) -> {ok, #role{}} | {false, binary()}.
shared_reward(Role) ->
    IsDayShare = var:get_var(Role, five, ?var_day_five_recruit_share, ?false),
    case IsDayShare of
        ?false ->
            IsShare = var:get_var(Role, other, ?var_other_recruit_share, ?false),
            Gains = case IsShare of
                        ?false ->
                            [#gain{label = gold, val = ?recruit_const_share_role}];
                        ?true ->
                            [#gain{label = gold, val = ?recruit_const_share_day}]
                    end,
            case role_gain:do_notice(Role, Gains) of
                {ok, GainRole} ->
                    VarRole = var:set_var(GainRole, five, ?var_day_five_recruit_share, ?true),
                    NewRole = var:set_var(VarRole, other, ?var_other_recruit_share, ?true),
                    log:log_gain(Gains, Role, NewRole, ?log_recruit, util:fbin("召唤分享[Share:~w,DayShare:~w]", [IsShare, IsDayShare])),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]领取分享奖励失败:~w", [Role#role.name, Err]),
                    {false, ?T("领取分享奖励失败")}
            end;
        _ ->
            {false, ?T("今日已领取过分享奖励")}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 计算召唤消耗
calc_gl(?recruit_type_once, ?recruit_cost_type_gold, #{exchange_once := Exchange, exchange_once_gain := Gains}) ->
    {Exchange, Gains};
calc_gl(?recruit_type_once, ?recruit_cost_type_gold, #{exchange_once := Exchange}) ->
    {Exchange, []};
calc_gl(?recruit_type_ten, ?recruit_cost_type_gold, #{exchange_five := Exchange, exchange_five_gain := Gains}) ->
    {Exchange, Gains};
calc_gl(?recruit_type_once, ?recruit_cost_type_item, #{item_once := LossItems}) ->
    {LossItems, []};
calc_gl(?recruit_type_ten, ?recruit_cost_type_item, #{item_five := LossItems}) ->
    {LossItems, []};
calc_gl(?recruit_type_once, ?recruit_cost_type_ext_item, #{ext_item_once := LossItems}) ->
    {LossItems, []};
calc_gl(?recruit_type_ten, ?recruit_cost_type_ext_item, #{ext_item_five := LossItems}) ->
    {LossItems, []};
calc_gl(_Times, _CostType, _Data) ->
    {[], []}.

%% @doc 免费单抽
draw_by_free(Role, Data = #{group_id := GroupId}, Times, FreeTimesL) ->
    case draw_process(Role, Data, Times, ?recruit_cost_type_free, []) of
        {ok, DrawRole} ->
            EndTime = date:unixtime() + date:now_diff(tomorrow, {5, 0, 0}),
            NewFreeTimesL = lists:keystore(GroupId, 1, FreeTimesL, {GroupId, EndTime, 0}),
            NewRole = var:set_var(DrawRole, five, ?var_day_five_recruit_used_free_times, NewFreeTimesL),
            LogMsg = get_log_msg(GroupId, ?recruit_cost_type_free, Times),
            log:save(join, {NewRole, ?LS("产出类玩法"), LogMsg}),
            push_base_info(GroupId, NewRole),
            NewRole1 = case GroupId of
                           100 ->
                               role_trigger:fire([#evt_normal_recruit{count = Times}], NewRole);
                           300 ->
                               {ok, Role1} = holiday_lucky_dog_lib:fire(NewRole, evt_high_recruit, 1),
                               role_trigger:fire([#evt_high_recruit{count = Times}], Role1);
                           _ ->
                               NewRole
                       end,
            {ok, NewRole1};
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 召唤过程
draw_process(Role, GroupData = #{group_id := GroupId}, Times, CostType, GL) ->
    Stats = stats(GroupId, Role),
    DrawTimes = maps:get(draw_times, Stats, 0),
    FiveCount = maps:get(five_count, Stats, 0), % 已经五连抽的次数
%%    MustFiveSS = maps:get(must_five_ss_n, GroupData, 0),
%%    FiveNotSS = maps:get(five_not_ss_times, Stats, 0), % 五连抽没出SS英雄次数
%%    Rem = (MustFiveSS - FiveNotSS - 1) * ?recruit_type_ten,
%%    IsDrawPartner = util:if_true(Rem =:= 0 andalso Times =:= ?recruit_type_ten, ?true, ?false), %% 由于每次五连只允许出一次英雄，用于校验本次是否为必出那次，若为必出，则普通次数禁出英雄
    Args = #{stats => Stats, draw_type => Times, old_draw_times => DrawTimes, old_five_count => FiveCount },
    case role_gain:do(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
        {ok, LossRole, _} ->
            case draw_process(LossRole, GroupData, Times, Args) of
                {ok, Rewards, NewArgs} ->
                    put(draw_process_partners, []),
                    RecruitHeroOnce = maps:get(recruit_hero_gain, GroupData, []),
                    RecruitHeroGain = [{ItemBid, ItemNum * Times}  || {ItemBid, ItemNum} <- RecruitHeroOnce],
                    RewardArgs = split_rewards(Rewards, LossRole, #{}),
                    GainValL = maps:get(items, RewardArgs, []),
                    Chips = maps:get(partner_chips, RewardArgs, []),
                    NoticeL = maps:get(notice, RewardArgs, []),
                    Gains = format:val_to_gain(GainValL ++ RecruitHeroGain, make_recruit),
%%                    ?DEBUG("[~ts]召唤获得[Times:~w, Rewards:~w, Stats:~w]", [LossRole#role.name, Times, RewardArgs, maps:get(stats, NewArgs)]),
                    case role_gain:do(LossRole, Gains) of
                        {ok, NRole} ->
                            NewLimitInfo = maps:get(limit_info, NewArgs),
                            NewStats = maps:get(stats, NewArgs),
                            UpdateRole = update_stats(GroupId, NewStats, NRole),
                            PushPartnerBids = case erase(draw_process_partners) of
                                                  Temp when is_list(Temp) -> Temp;
                                                  _ -> []
                                              end,
                            Flag = have_five_star(PushPartnerBids),     %% 是否有五星英雄
                            MustFiveStarTime = var:get_var(UpdateRole, other, ?var_other_must_five_star_time, 10),
                            {NewFiveRole, NewMustFiveStarTime} = new_must_time(UpdateRole, MustFiveStarTime, Flag, GroupId),
                            role:pack_send(NewFiveRole, 23201, {GroupId, Times, 0, GainValL, PushPartnerBids, Chips, NewMustFiveStarTime}),
                            recruit_mgr:save(NewLimitInfo),
                            TimerRole = set_broadcast_timer(NewFiveRole, NoticeL, GroupId, CostType),
                            NRole1 = cystal_resonate:fire(TimerRole),
                            NewRole0 = role_trigger:fire([#evt_recruit{group = GroupId, count = Times, partner_infos = PushPartnerBids}, #r_evt_first_recruit{cache = #{group_id => GroupId, partner_infos => PushPartnerBids}}], NRole1),
                            NewRole = days_rank_mgr:in_rank(recruit, NewRole0, Times),
                            case Times =:= ?recruit_type_ten of
                                true -> push_group(NewRole, GroupData);
                                _ -> skip
                            end,
                            LogMsg = get_log_msg(GroupId, CostType, Times),
                            log:log_gain(GL ++ Gains, Role, NewRole, LogMsg, util:fbin("CostType:~w,times:~w, 获得:~w，数据:~w", [CostType, Times, RewardArgs, NewStats])),
                            {ok, NewRole};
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

new_must_time(UpdateRole, MustFiveStarTime, Flag, GroupId) ->
    case GroupId =:= 300 of
        true ->
            case MustFiveStarTime =:= 0 of
                true ->
                    {UpdateRole, 0};
                _ ->
                    case Flag of
                        true ->
                            NewTime = 0,
                            FiveRole = var:set_var(UpdateRole, other, ?var_other_must_five_star_time, NewTime),
                            {FiveRole, NewTime};
                        _ ->
                            NewTime = max(0, MustFiveStarTime - 1),
                            FiveRole = var:set_var(UpdateRole, other, ?var_other_must_five_star_time, NewTime),
                            {FiveRole, NewTime}
                    end
            end;
        _ ->
            {UpdateRole, MustFiveStarTime}
    end.

have_five_star([]) ->
    false;
have_five_star([{_, Star} | Rest]) ->
    case Star >= 5 of
        true ->
            true;
        _ ->
            have_five_star(Rest)
    end.

%% @doc 召唤抽取过程
draw_process(Role = #role{id = RoleId}, GroupData = #{group_id := GroupId}, Times, Args) ->
    RandList = recruit_data:group_items(GroupId),
    LimitInfo = limit_info({RoleId, GroupId}),
    case draw_times(Role, Times, GroupData, RandList, Args#{limit_info => LimitInfo}) of
        {ok, NewArgs} ->
            Rewards = maps:get(rewards, NewArgs),
            {ok, Rewards, NewArgs};
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 次数循环
draw_times(Role, Times, GroupData, RandList, Args = #{stats := Stats, limit_info := LimitInfo}) when Times > 0 ->
    DrawTimes = maps:get(draw_times, Stats, 0),
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    CurDrawTimes = DrawTimes + 1,
    CurClassDrawTimes = util:if_true(DrawType =:= ?recruit_type_once, calc_one_draw_time(Stats) + 1, CurDrawTimes),
    Steps = [must_partner_five, hit_five_star, must_five_serise, must_partner, must_not_in_m_times, must_after_m_times, hit_must_not_after_m_times, hit_must_after_m_times, weight],
    case draw_steps(Steps, CurDrawTimes, GroupData, RandList, Role, Args) of
        {ok, NewArgs} ->
            NStats = maps:get(stats, NewArgs),
            IsFiveStar = maps:get(is_five_star, NewArgs, 0),
            NewStats =
                case IsFiveStar =:= ?true of
                    true -> NStats#{draw_times => CurDrawTimes, last_hit_five_star => CurDrawTimes};
                    _ -> NStats#{draw_times => CurDrawTimes}
                end,
            DrawOut = maps:get(draw_out, NewArgs),
            NewLimitInfo = update_limit_info(DrawOut, CurDrawTimes, CurClassDrawTimes, LimitInfo),
%%            ?DEBUG("[~ts] 召唤次数循环[CurTimes:~w, Times:~w, DrawOut:~w, Limit:~w]", [Role#role.name, CurDrawTimes, Times, DrawOut, maps:get(maps:get(id, maps:get(draw_out, NewArgs, #{}), 0), NewLimitInfo#recruit_limit.info, undefined)]),
            draw_times(Role, Times - 1, GroupData, RandList, NewArgs#{stats => NewStats, limit_info => NewLimitInfo, draw_out => #{}, is_five_star => 0});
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
draw_steps(must_partner_five, _CurTimes, _GroupData, _RandList, #role{platform = <<"verifyios">>}, Args) -> % 提审服从专用列表里召唤
    PIdList = ?verifyios_all_partners,
    ItemBidList = [ItemBid || ItemBid <- item_data:all(), ItemBid >= 20000, ItemBid =< 29999],
    Fun = fun(ItemBid) ->
            case item_data:get(ItemBid) of
                #item_base{effect = [{27, {PId,_,_}}]} ->
                    lists:member(PId, PIdList);
                _ ->
                    false
            end
        end,
    List = lists:filter(Fun, ItemBidList),
    case list_util:rand(List) of
        PtnBid when is_integer(PtnBid) ->
            Rewards = maps:get(rewards, Args, []),
            DrawOut = #{id => 0, class_id => 0, num => 1, bid => PtnBid, rand_type => ?recruit_rand_type_partner},
            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}};
        _ ->
            {ok, Args}
    end;
draw_steps(must_partner_five, CurTimes, #{group_id := GroupId}, _RandList, _Role, Args = #{stats := Stats}) -> % 五连必出指定库的英雄
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    case DrawType =:= ?recruit_type_ten of
        true ->
            OldDrawTimes = maps:get(old_draw_times, Args, 0),
            OldFiveCount = maps:get(old_five_count, Args, 0),
            CurFiveTimes = (OldFiveCount * ?recruit_type_ten) + (CurTimes - OldDrawTimes),
            case recruit_data:group_must({GroupId, DrawType, CurFiveTimes}) of
                #{id := PtnBidL} ->    %% 若为五连抽必出，则为随机库ID
                    case CurTimes rem ?recruit_type_ten =:= 0 of
                        true ->
                            FiveCount = maps:get(five_count, Stats, 0), % 已经五连抽的次数
                            {PtnBid, _} = list_util:keyrand(PtnBidL, 2),
                            Rewards = maps:get(rewards, Args, []),
                            DrawOut = #{id => 0, class_id => 0, num => 1, bid => PtnBid, rand_type => ?recruit_rand_type_partner},
                            NextFiveCount = FiveCount + 1,
                            NewStats = Stats#{five_count => NextFiveCount},
                            {ok, Args#{stats => NewStats, rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}};
                        _ ->
                            {PtnBid, _} = list_util:keyrand(PtnBidL, 2),
                            Rewards = maps:get(rewards, Args, []),
                            DrawOut = #{id => 0, class_id => 0, num => 1, bid => PtnBid, rand_type => ?recruit_rand_type_partner},
                            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}}
                    end;
                _ ->
                    {ok, Args}
            end;
        _ ->
            {ok, Args}
    end;
draw_steps(must_five_serise, CurTimes, GroupData = #{group_id := GroupId}, RandList, Role, Args = #{stats := Stats, limit_info := #recruit_limit{info = LimitInfo}}) -> % 每N次5连抽必出
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    case DrawType =:= ?recruit_type_ten andalso CurTimes rem ?recruit_type_ten =:= 0 of
        true ->
            MustFiveSS = maps:get(must_five_ss_n, GroupData, 0),
            FiveCount = maps:get(five_count, Stats, 0), % 已经五连抽的次数
            FiveNotSS = maps:get(five_not_ss_times, Stats, 0), % 五连抽没出SS英雄次数
%%            ?DEBUG("[~ts]召唤CurTimes:~w五连抽FiveNotSS:~w", [Role#role.name, CurTimes, FiveNotSS]),
            NextFiveCount = FiveCount + 1,
            NewFiveNotSS = FiveNotSS + 1,
            case MustFiveSS > 0 of
                true ->
                    %% 五连特殊筛选，避免连续三次出相同英雄
                    Fun = fun(#{id := Id, hit_must_not_after_m_times := N}) when N > 0 ->
                            IdLimit = maps:get(Id, LimitInfo, #{}),
                            HitN = maps:get(last2_hit_n, IdLimit, 0),
                            util:if_true(HitN=:=0, true, N < CurTimes - HitN);
                        (_) -> true
                    end,
                    NewRandList = lists:filter(Fun, RandList),
                    must_five_serise_step(DrawType, GroupId, NextFiveCount, FiveNotSS, must_five_ss_n, NewRandList, Role, Args);
                false ->
                    {ok, Args#{stats => Stats#{five_count => NextFiveCount, five_not_ss_times => NewFiveNotSS}}}
            end;
        _ ->
            {ok, Args}
    end;
draw_steps(must_partner, CurTimes, #{group_id := GroupId}, _RandList, _Role, Args) -> % 指定次数必出伙伴
    Rewards = maps:get(rewards, Args, []),
    DrawType = ?recruit_type_once,
    case recruit_data:group_must({GroupId, DrawType, CurTimes}) of
        #{id := PtnBidL} ->
            {PtnBid, _} = list_util:keyrand(PtnBidL, 2),
            IsNotice = case item_data:get(PtnBid) of
                           #item_base{effect = [{?item_effect_add_lev_partner, {_, 5, _}}]} -> 1;
                           _ -> 0
                       end,
            DrawOut = #{id => 0, class_id => 0, num => 1, bid => PtnBid, rand_type => ?recruit_rand_type_partner, is_notice => IsNotice}, % 不计入限制信息，所以id设为0
            NewRewards = [DrawOut | Rewards],
            {ok, Args#{rewards => NewRewards, draw_out => DrawOut, is_break => true}};
        undefined ->
            {ok, Args}
    end;
draw_steps(hit_five_star, CurTimes, GroupData = #{group_id := GroupId}, RandList, _Role, Args = #{stats := Stats, limit_info := #recruit_limit{info = LimitInfo}}) -> % 按权重抽取
    NotMustFiveStarL = maps:get(not_five_star_must, GroupData, []),
    LastHitFiveStar = maps:get(last_hit_five_star, Stats, CurTimes),
    GroupRandL = recruit_data:group_items(GroupId),
    RandType = ?recruit_rand_type_partner,
    case NotMustFiveStarL of
          [{NotMustFiveStarTimes, FiveStarRandList} | _] when CurTimes - LastHitFiveStar > NotMustFiveStarTimes ->
              {ClassId, _} = util:rand_list(FiveStarRandList, 2),
              ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= ClassId],
              DoList = case ClassL of
                           [_ | _] -> ClassL;
                           _ -> [RandCfg || RandCfg = #{class_id := CfgClassId} <- GroupRandL, CfgClassId =:= ClassId]
                       end,
              case maps_util:rand(DoList, weight) of
                  Cfg = #{id := Id, num := Num, bid := Bid} ->
                      IsNotice = maps:get(is_notice, Cfg, 0),
                      Rewards = maps:get(rewards, Args, []),
                      IdLimit0 = maps:get(Id, LimitInfo, #{}),
                      HitN0 = maps:get(last_hit_n, IdLimit0, 0),
                      IsFirst = util:if_true(HitN0 =:= 0, ?true, ?false),
                      IsFiveStar = case item_data:get(Bid) of
                                       #item_base{effect = [{?item_effect_add_lev_partner, {_, 5, _}}]} -> 1;
                                       _ -> util:if_true(CurTimes == LastHitFiveStar, 1, 0) %% 假如是初始值，则直接重新开始算
                                   end,
                      DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice, is_first => IsFirst},
                      {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true, is_five_star => IsFiveStar}};
                  _ ->
                      {false, ?T("没有随机道具可以抽取")}
              end;
          _ ->
              {ok, Args}
      end;
draw_steps(weight, CurTimes, #{group_id := GroupId}, RandList, _Role, Args = #{stats := Stats, limit_info := #recruit_limit{info = LimitInfo}}) -> % 按权重抽取
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    LastHitFiveStar = maps:get(last_hit_five_star, Stats, CurTimes),
    RandClassL = recruit_data:rand_class({DrawType, GroupId}),
    GroupRandL = recruit_data:group_items(GroupId),
    OneDrawTimes = calc_one_draw_time(Stats) + 1,
    Fun = fun({ClassId, _, _, N}) when N > 0 ->
        IdLimit = maps:get(ClassId, LimitInfo, #{}),
        HitN = maps:get(last_hit_n, IdLimit, 0),
        util:if_true(DrawType =:= ?recruit_type_ten, N < CurTimes - HitN, util:if_true(HitN =:= 0, true, N < OneDrawTimes - HitN));
        (_) -> true
    end,
    RandClassL1 = lists:filter(Fun, RandClassL),
    RandType = ?recruit_rand_type_partner,
    {ClassId, _, _, _} = util:rand_list(RandClassL1, 3),
    ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= ClassId],
    DoList = case ClassL of
                 [_ | _] -> ClassL;
                 _ -> [RandCfg || RandCfg = #{class_id := CfgClassId} <- GroupRandL, CfgClassId =:= ClassId]
             end,
    case maps_util:rand(DoList, weight) of
        Cfg = #{id := Id, num := Num, bid := Bid} ->
            IsNotice = maps:get(is_notice, Cfg, 0),
            Rewards = maps:get(rewards, Args, []),
            IdLimit0 = maps:get(Id, LimitInfo, #{}),
            HitN0 = maps:get(last_hit_n, IdLimit0, 0),
            IsFirst = util:if_true(HitN0 =:= 0, ?true, ?false),
            IsFiveStar = case item_data:get(Bid) of
                           #item_base{effect = [{?item_effect_add_lev_partner, {_, 5, _}}]} -> 1;
                           _ -> util:if_true(CurTimes == LastHitFiveStar, 1, 0) %% 假如是初始值，则直接重新开始算
                       end,
            DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice, is_first => IsFirst},
            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true, is_five_star => IsFiveStar}};
        _ ->
            {false, ?T("没有随机道具可以抽取")}
    end;
draw_steps(must_not_in_m_times, CurTimes, _GroupData, RandList, _Role, Args) -> % M次以内必不出
    NewRandList = [Cfg || Cfg = #{must_not_in_m_times := N} <- RandList, N =:= 0 orelse CurTimes > N],
    {ok, NewRandList, Args};
draw_steps(must_after_m_times, CurTimes, _GroupData, RandList, _Role, Args) -> % M次后必出
    NewRandList = [Cfg || Cfg = #{must_after_m_times := N} <- RandList, N =:= 0 orelse CurTimes > N],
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
draw_steps(hit_must_after_m_times, CurTimes, _GroupData, RandList, _Role, Args = #{limit_info := #recruit_limit{info = LimitInfo}}) -> % 抽中后，M次后必出
    Fun = fun(#{id := Id, hit_must_after_m_times := N}) when N > 0 ->
                  IdLimit = maps:get(Id, LimitInfo, #{}),
                  HitN = maps:get(last_hit_n, IdLimit, 0),
                  N > CurTimes - HitN;
             (_) -> false
          end,
    NewRandList = lists:filter(Fun, RandList),
    {ok, NewRandList, Args};
draw_steps(Step, _CurTimes, GroupData, _RandList, Role, Args) ->
    ?ERR("[~ts]未知的召唤随机过程步骤[Step:~w][Data:~w][Args:~w]", [Role#role.name, Step, GroupData, Args]),
    {false, ?T("未知的随机步骤")}.

%% @doc 检查召唤条件
check_cond(Role = #role{partner_bag = #partner_bag{num = Num, partner_list = List}, m_vip = #m_vip{lev = VipLev}}, GroupId, Times, _CostType) ->
    NewNum = Num + partner:get_bag_num(Role),
    case NewNum >= length(List) + Times of
        true ->
            case GroupId =/= 400 orelse VipLev >= recruit_data:get_const(recruit_vip) of
                true ->
                    case recruit_data:get_group(GroupId) of
                        Data = #{draw_list := DrawL} ->
                            case lists:member(Times, DrawL) of
                                true ->
                                    check_open(Role, Data);
                                false ->
                                    {false, ?T("召唤次数有误")}
                            end;
                        _ ->
                            {false, ?T("未知的卡池")}
                    end;
                _ ->
                    {false, util:fbin("需要达到VIP~w才可召唤", [recruit_data:get_const(recruit_vip)])}
            end;
        _ ->
            {false, ?T("英雄背包已满, 不能召唤英雄")}
    end.

%% @doc 满足剧情副本开放的召唤池
open_dun_list([], _Role, Acc) -> Acc;
open_dun_list([Cfg | T], Role, Acc) ->
    NewAcc =
        case check_open(Role, Cfg) of
            {ok, _} -> [Cfg | Acc];
            _ -> Acc
        end,
    open_dun_list(T, Role, NewAcc).

%% @doc 检查剧情副本开放
check_open(Role = #role{}, Data) ->
    case maps:get(limit_id, Data, []) of
        [] ->
            {ok, Data};
        CondList = [_ | _] ->
            case check_open_cond(CondList, Role) of
                true ->
                    {ok, Data};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("未达到该召唤池开启条件")}
    end.

%% 多条件
check_open_cond([], _Role) -> true;
check_open_cond([{open_day, OpenDay}|Rest], Role) ->
    case game_lib:server_open_time(day) >= OpenDay of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("开服天数不足")}
    end;
check_open_cond([{dun, DunId}|Rest], Role) ->
    case dungeon:is_pass(Role, DunId) of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("通过卡达尔森林2开启")}
    end;
check_open_cond([{lev, LimitLev}|Rest], Role = #role{lev =Lev}) ->
    case LimitLev =< Lev of
        true ->
            check_open_cond(Rest, Role);
        false ->
            {false, ?T("未达到相应等级")}
    end.

%% @doc 开放的召唤池
open_list([], _Role, Acc) -> Acc;
open_list([H | T], Role, Acc) ->
    NewAcc = case open_info(H, Role) of
                 {ok, Info} -> [Info | Acc];
                 _ -> Acc
             end,
    open_list(T, Role, NewAcc).
open_info(Cfg = #{draw_list := DrawL = [_ | _], group_id := GroupId}, Role) ->
    L = var:get_var(Role, five, ?var_day_five_recruit_used_free_times, []),
    Acc = make_open_info(DrawL, Cfg, Role, L, []),
    {ok, {GroupId, Acc}};
open_info(Cfg, Role) ->
    ?ERR("[~ts]没有召唤次数列表:~w", [Role#role.name, Cfg]),
    false.

%% @doc 创建开放的召唤池信息
make_open_info([], _Cfg, _Role, _L, Acc) -> Acc;
make_open_info([H | T], Cfg, Role, L, Acc) ->
    NewAcc = case make_open_info(H, Cfg, Role, L) of
                 {ok, Info} -> [Info | Acc];
                 _ -> Acc
             end,
    make_open_info(T, Cfg, Role, L, NewAcc).
make_open_info(Times = ?recruit_type_once, #{group_id := GroupId}, _Role, L) ->
    {DrawFreeCount, CdTime} = case lists:member(GroupId, ?recruit_const_free_group_id) of   %% 加默认值，方便客户端处理
        true ->
            case lists:keyfind(GroupId, 1, L) of
                false -> {1, 0};
                {_, CdTimeT, _} -> {0, CdTimeT};
                _ -> {0, 0}
            end;
        _ -> {0, 0}
    end,
    {ok, {Times, [{?recruit_draw_free_count, DrawFreeCount, <<>>}, {?recruit_draw_free_cd_time, CdTime, <<>>}]}};
make_open_info(Times = ?recruit_type_ten, _Cfg, _Role, _L) ->
    {ok, {Times, [{?recruit_draw_free_count, 0, <<>>}, {?recruit_draw_free_cd_time, 0, <<>>}]}};
make_open_info(_Times, Cfg, Role, _L) ->
    ?ERR("[~ts]未处理的召唤次数:~w", [Role#role.name, Cfg]),
    false.

%% @doc 推送召唤基本信息
push_base_info(Role) ->
    push_base_info(?recruit_const_free_group_id, Role).

push_base_info([], _Role) ->
    ok;
push_base_info([GroupId|Rest], Role) ->
    push_base_info(GroupId, Role),
    push_base_info(Rest, Role),
    ok;
push_base_info(GroupId, Role) ->
    FreeTimesL = var:get_var(Role, five, ?var_day_five_recruit_used_free_times, []),
    FreeTimes = list_util:keyfind(GroupId, 1, FreeTimesL, {GroupId, 0, 0}),
    role:pack_send(Role, 23202, FreeTimes),
    ok.

%% @doc 推送单个卡库信息
push_group(Role, GroupData) ->
    List = open_list([GroupData], Role, []),
    role:pack_send(Role, 23204, {List}),
    ok.

%% @doc 指定卡池的随机过程信息
stats(GroupId, #role{m_recruit = #m_recruit{list = List}}) ->
    case lists:keyfind(GroupId, #recruit_info.group_id, List) of
        #recruit_info{stats = Stats} -> Stats;
        _ ->  init_stats(GroupId)                      % 使用的Key最好都在这里初始化
    end.

init_stats(GroupId) ->
    Data = recruit_data:get_group(GroupId),
    DiscountTime = maps:get(limit_dist_five_time, Data, 0),
    EndTime = util:if_true(DiscountTime =:= 0, 0, date:unixtime() + ?minu_s(DiscountTime)),
    #{
        draw_times => 0,                  % 历史总召唤次数
        five_count => 0,                  % 历史五连抽次数，即五连抽一次，此变量加一次，而一次五连抽，会计入五次draw_times
        five_not_ss_times => 0,           % 五连抽不中SS的次数
        discount_endtine => EndTime,       % 五连抽折扣结束时间
        discount_count => 0,               % 已用五连折扣次数
        last_hit_five_star => 0            % 上次抽出五星英雄
    }.

%% @doc 更新指定卡池的随机过程信息
update_stats(GroupId, Stats, Role = #role{m_recruit = MRecruit = #m_recruit{list = List}}) ->
    case lists:keyfind(GroupId, #recruit_info.group_id, List) of
        Info = #recruit_info{} ->
            NewList = lists:keystore(GroupId, #recruit_info.group_id, List, Info#recruit_info{stats = Stats}),
            Role#role{m_recruit = MRecruit#m_recruit{list = NewList}};
        false ->
            Role#role{m_recruit = MRecruit#m_recruit{list = [#recruit_info{group_id = GroupId, stats = Stats} | List]}}
    end.

%% @doc 召唤限制信息
limit_info(Key) ->
    case recruit_mgr:lookup(Key) of
        {ok, Info = #recruit_limit{}} -> Info;
        _ ->                                    % 使用的Key最好都在这里初始化
            Info = #{
                last_hit_n => 0                 % 上次被抽中时，draw_times的次数
                ,last2_hit_n => 0               % 上上次被抽中时，draw_times的次数
            },
            #recruit_limit{key = Key, info = Info}
    end.

%% @doc 更新限制信息
update_limit_info(#{id := Id, class_id := ClassId}, Times, ClassTimes, LimitInfo = #recruit_limit{info = Info}) when Id > 0 ->
    IdLimit = maps:get(Id, Info, #{}),
    ClassLimt = maps:get(ClassId, Info, #{}),
    LastN = maps:get(last_hit_n, IdLimit, 0),
    NewInfo = Info#{Id => IdLimit#{last_hit_n => Times, last2_hit_n => LastN}, ClassId => ClassLimt#{last_hit_n => ClassTimes}},
    LimitInfo#recruit_limit{info = NewInfo};
update_limit_info(_DrawOut, _Times, _ClassTimes, LimitInfo) -> LimitInfo.

%% @doc 拆分奖励
split_rewards([], _Role, Args) -> Args;
split_rewards([Cfg = #{rand_type := ?recruit_rand_type_partner, bid := Bid, num := Num} | T], Role, Args) ->
    IsNotice = maps:get(is_notice, Cfg, 0),
    NoticeL = maps:get(notice, Args, []),
    case Num > 1 of
        true -> ?INFO("[~ts]抽中了多个整卡伙伴道具:~w，只处理1个的情况", [Role#role.name, Cfg]);
        _ -> ok
    end,
    NewArgs =
        case item_data:get(Bid) of
            #item_base{effect = Eff} ->
                case lists:keyfind(?item_effect_add_partner, 1, Eff) of
                    {_, PtnBid} ->
                        PtnBids = maps:get(partner_bids, Args, []),
                        Items = maps:get(items, Args, []),
                        NewItems = [{Bid, 1} | Items],
                        Args#{items => NewItems, partner_bids => [PtnBid | PtnBids]};
                    _ ->
                        case lists:keyfind(?item_effect_add_lev_partner, 1, Eff) of
                            {_, {PtnBid, InitStar, _}} ->
                                PtnBids = maps:get(partner_bids, Args, []),
                                Items = maps:get(items, Args, []),
                                NewItems = [{Bid, 1} | Items],
                                NewNoticeL = util:if_true(IsNotice =:= 1, [{PtnBid, InitStar}| NoticeL], NoticeL),
                                Args#{items => NewItems, partner_bids => [PtnBid | PtnBids], notice => NewNoticeL};
                            _ ->
                                ?ERR("[~ts]拆分未知的召唤道具奖励[Bid:~w]", [Role#role.name, Bid]),
                                Args
                        end
                end;
            _ ->
                ?ERR("[~ts]拆分未知的召唤道具奖励[Bid:~w]", [Role#role.name, Bid]),
                Args
        end,
    split_rewards(T, Role, NewArgs);
split_rewards([#{bid := Bid, num := Num} | T], Role, Args) ->
    Items = maps:get(items, Args, []),
    NewItems = [{Bid, Num} | Items],
    split_rewards(T, Role, Args#{items => NewItems}).

%% @doc 设置免费召唤
set_free(Role = #role{m_recruit = MRecruit}) ->
    NewMRecruit = MRecruit#m_recruit{free_cd_end = 0},
    NewRole = Role#role{m_recruit = NewMRecruit},
    push_base_info(NewRole),
    {ok, NewRole}.

%% @doc 设置传闻定时
set_broadcast_timer(Role, PartnerBids = [_ | _], GroupId, CostType) -> % 大概4s一个特效
    #gain_loss_opts{split_str = SplitStr} = #gain_loss_opts{},
    Fun = fun({Bid, InitStar}, Acc) ->
        case partner_data:get_base(Bid) of
            PtnData = #partner_base_data{} when InitStar == 5 ->
                Msg = util:fbin(?T("~w星橙色英雄~ts"), [InitStar, color:format({partner, PtnData})]),
                case Acc of
                    <<>> -> Msg;
                    _ -> <<Acc/binary, SplitStr/binary, Msg/binary>>
                end;
            _ -> Acc
        end
    end,
    PtnMsg = lists:foldl(Fun, <<>>, PartnerBids),
    case PtnMsg of
        <<>> -> Role;
        _ ->
            Msg =
                case GroupId of
                    100 when CostType =:= ?recruit_cost_type_ext_item ->
                        color:msg(?T("吉运当头，尊贵的冒险家~ts使用幸运冒险召唤卷在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("普通召唤")}, PtnMsg]);
                    100 -> color:msg(?T("冒险家~ts在~ts中获得~ts，简直欧皇附体！"), [{role, Role#role.name}, {role_name, ?T("普通召唤")}, PtnMsg]);
                    200 when CostType =:= ?recruit_cost_type_ext_item ->
                        color:msg(?T("吉运当头，尊贵的冒险家~ts使用幸运冒险召唤卷在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("友情召唤")}, PtnMsg]);
                    200 -> color:msg(?T("欧气满满的冒险家~ts在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("友情召唤")}, PtnMsg]);
                    300 when CostType =:= ?recruit_cost_type_ext_item ->
                        color:msg(?T("吉运当头，尊贵的冒险家~ts使用幸运冒险召唤卷在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("高级召唤")}, PtnMsg]);
                    300 -> color:msg(?T("吉运当头，冒险家~ts在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("高级召唤")}, PtnMsg]);
                    400 when CostType =:= ?recruit_cost_type_ext_item ->
                        color:msg(?T("吉运当头，尊贵的冒险家~ts使用幸运冒险召唤卷在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("积分召唤")}, PtnMsg]);
                    400 -> color:msg(?T("吉运当头，冒险家~ts在~ts中获得~ts"), [{role, Role#role.name}, {role_name, ?T("积分召唤")}, PtnMsg]);
                    _ -> color:msg(?T("吉运当头，冒险家~ts成功召唤出~ts"), [{role, Role#role.name}, PtnMsg])
                end,
            Timeout = length(PartnerBids) * 4 * 1000,
            BroadTimer = #timer{id = {recruit_broadcast, date:unixtime()}, timeout = Timeout, m = ?MODULE, f = broadcast, a = [Msg]},
            role_timer:set(BroadTimer, Role)
    end;
set_broadcast_timer(Role, _, _, _) ->
    Role.

%% @doc 五连抽必出
must_five_serise_step(DrawType, GroupId, NextFiveCount, FiveNotSS, FiveSeriseType, RandList, Role, Args = #{stats := Stats, limit_info := #recruit_limit{info = LimitInfo}}) ->
    RandType = ?recruit_rand_type_partner,
    case recruit_data:class_ids({DrawType, GroupId, RandType}) of
        RandClassL = [_ | _] ->
            ClassL = [Cfg || Cfg = #{class_id := ClassIdCfg} <- RandList, lists:member(ClassIdCfg, RandClassL)],
            case maps_util:rand(ClassL, series_must_weight) of
                Cfg = #{id := Id, num := Num, bid := Bid, class_id := ClassId} ->
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    IdLimit0 = maps:get(Id, LimitInfo, #{}),
                    HitN0 = maps:get(last_hit_n, IdLimit0, 0),
                    IsFirst = util:if_true(HitN0 =:= 0, ?true, ?false),
                    DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice, is_first => IsFirst},
                    NewStats = case FiveSeriseType =:= must_five_ss_n of
                                   true -> Stats#{five_count => NextFiveCount, five_not_ss_times => 1};
                                   _ -> Stats#{five_count => NextFiveCount, five_not_ss_times => FiveNotSS + 1}
                               end,
                    NewArgs = Args#{stats => NewStats, rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true},
                    {ok, NewArgs};
                Err ->
                    ?ERR("[~ts]5连抽没有可以[~w]必出[Type:~w]英雄:~w", [Role#role.name, {DrawType, GroupId, RandType}, FiveSeriseType, Err]),
                    {false, ?T("没有必出的英雄")}
            end;
        _ ->
            ?ERR("[~ts]5连抽没有可以[~w]必出[Type:~w]英雄", [Role#role.name, {DrawType, GroupId, RandType}, FiveSeriseType]),
            {false, ?T("没有必出的英雄类型")}
    end.

%% @doc 计算单抽次数
calc_one_draw_time(#{draw_times := DrawTime,five_count := FiveCount}) ->
    DrawTime - FiveCount * 5;
calc_one_draw_time(_Stat) ->
    0.

get_log_msg(100, ?recruit_cost_type_free, Times) -> util:fbin(?LS("普通卡库~w连_免费召唤"), [Times]);
get_log_msg(100, ?recruit_cost_type_gold, Times) -> util:fbin(?LS("普通卡库~w连_钻石召唤"), [Times]);
get_log_msg(100, ?recruit_cost_type_item, Times) -> util:fbin(?LS("普通卡库~w连_道具召唤"), [Times]);
get_log_msg(100, ?recruit_cost_type_ext_item, Times) -> util:fbin(?LS("普通卡库~w连_特殊道具召唤"), [Times]);
get_log_msg(200, ?recruit_cost_type_free, Times) -> util:fbin(?LS("友情卡库~w连_免费召唤"), [Times]);
get_log_msg(200, ?recruit_cost_type_gold, Times) -> util:fbin(?LS("友情卡库~w连_钻石召唤"), [Times]);
get_log_msg(200, ?recruit_cost_type_item, Times) -> util:fbin(?LS("友情卡库~w连_道具召唤"), [Times]);
get_log_msg(200, ?recruit_cost_type_ext_item, Times) -> util:fbin(?LS("友情卡库~w连_特殊道具召唤"), [Times]);
get_log_msg(300, ?recruit_cost_type_free, Times) -> util:fbin(?LS("高级卡库~w连_免费召唤"), [Times]);
get_log_msg(300, ?recruit_cost_type_gold, Times) -> util:fbin(?LS("高级卡库~w连_钻石召唤"), [Times]);
get_log_msg(300, ?recruit_cost_type_item, Times) -> util:fbin(?LS("高级卡库~w连_道具召唤"), [Times]);
get_log_msg(300, ?recruit_cost_type_ext_item, Times) -> util:fbin(?LS("高级卡库~w连_特殊道具召唤"), [Times]);
get_log_msg(400, ?recruit_cost_type_free, Times) -> util:fbin(?LS("积分召唤~w连_免费召唤"), [Times]);
get_log_msg(400, ?recruit_cost_type_gold, Times) -> util:fbin(?LS("积分召唤~w连_钻石召唤"), [Times]);
get_log_msg(400, ?recruit_cost_type_item, Times) -> util:fbin(?LS("积分召唤~w连_道具召唤"), [Times]);
get_log_msg(400, ?recruit_cost_type_ext_item, Times) -> util:fbin(?LS("积分召唤~w连_特殊道具召唤"), [Times]);
get_log_msg(_, ?recruit_cost_type_free, Times) -> util:fbin(?LS("新卡库~w连_免费召唤"), [Times]);
get_log_msg(_, ?recruit_cost_type_gold, Times) -> util:fbin(?LS("新卡库~w连_钻石召唤"), [Times]);
get_log_msg(_, ?recruit_cost_type_item, Times) -> util:fbin(?LS("新卡库~w连_道具召唤"), [Times]);
get_log_msg(_, _, _) -> ?LS("未知卡库").

%% GM命令测试概率
gm_test_refresh(Role, _GroupId, _Times, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role, GroupId, Times, Num, Result) ->
    GroupData = recruit_data:get_group(GroupId),
    Stats = stats(GroupId, Role),
    Args = #{stats => Stats, draw_type => Times},
    Fun = fun(#{id := Bid, class_id := ClassId}, {BidL, ClassL}) ->
        {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
        {_, Num2} = list_util:keyfind(ClassId, 1, ClassL, {ClassId, 0}),
        NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
        NewClassL = lists:keystore(ClassId, 1, ClassL, {ClassId, Num2 + 1}),
        {NewBidL, NewClassL}
          end,
    case draw_process(Role, GroupData, Times, Args) of
        {ok, Rewards, NewArgs} ->
            NewResult = lists:foldl(Fun, Result, Rewards),
            NewLimitInfo = maps:get(limit_info, NewArgs),
            NewStats = maps:get(stats, NewArgs),
            UpdateRole = update_stats(GroupId, NewStats, Role),
            recruit_mgr:save(NewLimitInfo),
            gm_test_refresh(UpdateRole, GroupId, Times, Num-1, NewResult);
        _ ->
            {false, ?T("由于报错测试中断")}
    end.