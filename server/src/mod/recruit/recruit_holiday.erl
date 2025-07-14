%%%-------------------------------------------------------------------
%%% 活动召唤
%%% author yzq
%%%-------------------------------------------------------------------
-module(recruit_holiday).

%% API
-export([
        draw/3
        ,broadcast/2
        ,take_reward/1
        ,push_base/1
        ,trial_partner/2
        ,gm_test_refresh/5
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
-include("holiday.hrl").
-include("combat.hrl").
-include("unit.hrl").

%% @doc 召唤
-spec draw(#role{}, integer(), integer()) -> {ok, #role{}} | {false, binary()}.
draw(Role, Times, CostType) ->
    case check_cond(Role, Times) of
        {ok, Data} ->
            do_draw(Role, Data, Times, CostType);
        {false, Msg} ->
            {false, Msg}
    end.

do_draw(Role, GroupData, Times, ?recruit_cost_type_free) ->
    FreeTimes = var:get_var(Role, day, ?var_day_holiday_recruit_free_count, 0),
    case FreeTimes < 1 of
        true ->
            case draw_process(Role, GroupData, Times, []) of
                {ok, DrawRole} ->
                    NewRole = var:set_var(DrawRole, day, ?var_day_holiday_recruit_free_count, 1),
                    push_base(NewRole),
                    HolidayBid = maps:get(holiday_bid, GroupData, 0),
                    holiday:push_bid_can_reward(NewRole, HolidayBid),
                    log:save(join, {NewRole, ?LS("产出类玩法"), ?LS("活动召唤")}),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("免费次数已用尽")}
    end;
do_draw(Role, GroupData, Times, CostType) ->
    {LossItems, GainItems} = calc_gl(Times, CostType, GroupData),
    Loss = format:val_to_loss(LossItems, make_recruit),
    case Loss of
        [_ | _] ->
            Gains = format:val_to_gain(GainItems, make_recruit),
            GL = Loss ++ Gains,
            case draw_process(Role, GroupData, Times, GL) of
                {ok, NewRole} ->
                    push_base(NewRole),
                    log:save(join, {NewRole, ?LS("产出类玩法"), ?LS("活动召唤")}),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]活动召唤消耗有误Times:~w, CostType:~w, Data:~w", [Role#role.name, Times, CostType, GroupData]),
            {false, ?T("召唤消耗有误，无法召唤")}
    end.

%% @doc 计算召唤消耗
calc_gl(?recruit_type_once, ?recruit_cost_type_gold, GroupData) ->
    Loss = maps:get(loss_gold_once, GroupData, []),
    Gain = maps:get(gain_once, GroupData, []),
    {Loss, Gain};
calc_gl(?recruit_type_ten, ?recruit_cost_type_gold, GroupData) ->
    Loss = maps:get(loss_gold_ten, GroupData, []),
    Gain = maps:get(gain_ten, GroupData, []),
    {Loss, Gain};
calc_gl(?recruit_type_once, ?recruit_cost_type_item, GroupData) ->
    Loss = maps:get(loss_item_once, GroupData, []),
    Gain = maps:get(gain_once, GroupData, []),
    {Loss, Gain};
calc_gl(?recruit_type_ten, ?recruit_cost_type_item, GroupData) ->
    Loss = maps:get(loss_item_ten, GroupData, []),
    Gain = maps:get(gain_ten, GroupData, []),
    {Loss, Gain};
calc_gl(_Times, _CostType, _Data) ->
    {[], []}.

%% @doc 召唤传闻
-spec broadcast(#role{}, Msg :: binary()) -> ok.
broadcast(_Role, Msg) ->
    notice:broadcast(rumor, Msg),
    ok.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 召唤过程
draw_process(Role, GroupData = #{name := Name, camp_id := CampId, group_id := GroupId, holiday_bid := HolidayBid}, Times, GL) ->
    Stats = stats(CampId, Role),
    Args = #{stats => Stats, draw_type => Times},
    case role_gain:do(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
        {ok, LossRole, _} ->
            case do_draw_process(LossRole, GroupData, Times, Args) of
                {ok, Rewards, NewArgs} ->
                    put(draw_process_partners, []),
                    RewardArgs = split_rewards(Rewards, LossRole, #{}),
                    Items = maps:get(items, RewardArgs, []),
                    NoticeL = maps:get(notice, RewardArgs, []),
                    Gains = format:val_to_gain(Items, make_recruit),
                    HolidayName = maps:get(holiday_name, GroupData, <<>>),
%%                    ?DEBUG("[~ts]活动召唤获得[Times:~w, Rewards:~w, Stats:~w]", [LossRole#role.name, Times, RewardArgs, maps:get(stats, NewArgs)]),
                    case role_gain:do(LossRole, Gains) of
                        {ok, NRole} ->
                            NewLimitInfo = maps:get(limit_info, NewArgs),
                            NewStats = maps:get(stats, NewArgs),
                            UpdateRole = update_stats(CampId, NewStats, NRole),
                            NewRole = set_broadcast_timer(UpdateRole, NoticeL, HolidayName, HolidayBid),
                            PushPartnerBids = case erase(draw_process_partners) of
                                                  Temp when is_list(Temp) -> Temp;
                                                  _ -> []
                                              end,
                            MustFiveStarTime = var:get_var(NewRole, other, ?var_other_must_five_star_time, 10),
                            role:pack_send(NewRole, 23201, {GroupId, Times, 1, Items, PushPartnerBids, [], MustFiveStarTime}),
                            recruit_mgr:save_holiday(NewLimitInfo),
                            log:log_gain(GL ++ Gains, Role, NewRole, util:fbin(?T("运营活动_~ts"), [HolidayName]), util:fbin("召唤[类型:~ts, 召唤获得:~w]", [Name, RewardArgs])),
                            NRole1 = cystal_resonate:fire(NewRole),
                            NewRole1 = role_trigger:fire(#evt_recruit_lottery{count = Times}, NRole1),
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
do_draw_process(Role = #role{id = RoleId}, GroupData = #{group_id := GroupId, camp_id := CampId}, Times, Args) ->
    RandList = recruit_holiday_data:group_items(GroupId),
    LimitInfo = limit_info({RoleId, CampId}),
    case recruit_mgr:call({add, CampId, Times}) of
        {OldServerTimes, _NewServerTimes} ->
            case draw_times(Role, Times, GroupData, RandList, Args#{limit_info => LimitInfo, old_server => OldServerTimes + 1}) of
                {ok, NewArgs} ->
                    Rewards = maps:get(rewards, NewArgs),
                    {ok, Rewards, NewArgs};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("暂时无法召唤，请稍后重试")}
    end.

%% @doc 次数循环
draw_times(Role, Times, GroupData, RandList, Args = #{stats := Stats, limit_info := LimitInfo}) when Times > 0 ->
    DrawTimes = maps:get(draw_times, Stats, 0),
    CurDrawTimes = DrawTimes + 1,
    OldServerTimes = maps:get(old_server, Args, 1),
    Steps = [server_hit, is_first, hit_must_every_m_times, must_ten_serise, must_not_in_m_times, hit_must_not_after_m_times, weight],
    case draw_steps(Steps, CurDrawTimes, GroupData, RandList, Role, Args) of
        {ok, NewArgs} ->
            NStats = maps:get(stats, NewArgs),
            NewStats = NStats#{draw_times => CurDrawTimes},
            DrawOut = maps:get(draw_out, NewArgs),
            NewLimitInfo = update_limit_info(DrawOut, CurDrawTimes, LimitInfo),
%%            ?DEBUG("[~ts] 召唤次数循环[CurTimes:~w, Times:~w, DrawOut:~w, Limit:~w]", [Role#role.name, CurDrawTimes, Times, DrawOut, maps:get(maps:get(id, maps:get(draw_out, NewArgs, #{}), 0), NewLimitInfo#recruit_limit.info, undefined)]),
            draw_times(Role, Times - 1, GroupData, RandList, NewArgs#{stats => NewStats, limit_info => NewLimitInfo, draw_out => #{}, old_server => OldServerTimes + 1});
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
draw_steps(server_hit, _CurTimes, #{group_id := GroupId}, RandList, _Role, Args) -> %% 全服没N次就触发一次
    OldServerTimes = maps:get(old_server, Args, 1),
    ServerRandClassL = recruit_holiday_data:server_must_class(GroupId),
    case [ClassData  || ClassData =  {_, _, HitInSerTimes} <- ServerRandClassL, HitInSerTimes =/= 0, OldServerTimes rem HitInSerTimes =:= 0] of
        [] ->
            {ok, Args};
        [{ClassId, _, _} | _] ->
            ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= ClassId],
            case maps_util:rand(ClassL, weight) of
                Cfg = #{id := Id, num := Num, bid := Bid} ->
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    RandType = recruit_holiday_data:class_type(ClassId),
                    DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                    {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}};
                _ ->
                    {false, ?T("没有随机道具可以抽取")}
            end
    end;
draw_steps(is_first, _CurTimes, GroupData, RandList, _Role, Args = #{stats := Stats}) -> %% 首次抽取必出次数
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    OneDrawTimes = maps:get(one_draw_times, Stats, 0),
    CurOneDrawTimes = OneDrawTimes + 1,
    if
        DrawType =:= ?recruit_type_once andalso CurOneDrawTimes =:= 1->
            FirstClassId = maps:get(first_class_id, GroupData, 0),
            ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= FirstClassId],
            case maps_util:rand(ClassL, weight) of
                Cfg = #{id := Id, num := Num, bid := Bid} ->
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    RandType = recruit_holiday_data:class_type(FirstClassId),
                    DrawOut = #{id => Id, class_id => FirstClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                    NewStats = Stats#{one_draw_times => CurOneDrawTimes},
                    {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true, stats => NewStats}};
                _ ->
                    {false, ?T("没有随机道具可以抽取")}
            end;
        DrawType =:= ?recruit_type_once ->
            NewStats = Stats#{one_draw_times => CurOneDrawTimes},
            {ok, Args#{stats => NewStats}};
        true ->
            {ok, Args}
    end;
draw_steps(hit_must_every_m_times, CurTimes, #{group_id := GroupId}, RandList, Role, Args = #{limit_info := #recruit_limit{info = LimitInfo}}) -> % 每N次抽中必出
    Fun = fun(#{id := Id, hit_must_every_m_times := N}) when N > 0 ->
                IdLimit = maps:get(Id, LimitInfo, #{}),
                HitN = maps:get(last_hit_n, IdLimit, 0),
                N =< CurTimes - HitN;
              (_) -> false
         end,
    NewRandList = lists:filter(Fun, RandList),
    case NewRandList of
        [_ | _] ->
            case maps_util:rand(NewRandList, weight) of
                Cfg = #{id := Id, num := Num, bid := Bid, class_id := ClassId} ->
                    RandType = recruit_holiday_data:class_type(ClassId),
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                    NewArgs = Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true},
                    {ok, NewArgs};
                Err ->
                    ?ERR("[~ts]每X次连抽没有可以[~w]必出英雄:~w", [Role#role.name, {NewRandList, GroupId}, Err]),
                    {false, ?T("没有必出的英雄")}
            end;
        _ ->
            {ok, Args}
    end;
draw_steps(must_ten_serise, CurTimes, #{group_id := GroupId}, RandList, Role, Args) -> % 每N次10连抽必出
    DrawType = maps:get(draw_type, Args, ?recruit_type_once),
    IsBest = maps:get(is_best, Args, 0),
    case DrawType =:= ?recruit_type_ten andalso CurTimes rem ?recruit_type_ten =:= 0 andalso IsBest =:= 0 of
        true ->
            case maps_util:rand(RandList, series_must_weight) of
                Cfg = #{id := Id, num := Num, bid := Bid, class_id := ClassId} ->
                    RandType = recruit_holiday_data:class_type(ClassId),
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                    NewArgs = Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true},
                    {ok, NewArgs};
                Err ->
                    ?ERR("[~ts]5连抽没有可以[~w]必出英雄:~w", [Role#role.name, {DrawType, GroupId}, Err]),
                    {false, ?T("没有必出的英雄")}
            end;
        _ ->
            {ok, Args}
    end;
draw_steps(weight, CurTimes, #{group_id := GroupId}, RandList, _Role, Args = #{limit_info := #recruit_limit{info = LimitInfo}}) -> % 按权重抽取
    RandClassL = recruit_holiday_data:rand_class(GroupId),
    GroupRandL = recruit_holiday_data:group_items(GroupId),
    Fun = fun({ClassId, _, _, N}) when N > 0 ->
            IdLimit = maps:get(ClassId, LimitInfo, #{}),
            HitN = maps:get(last_hit_n, IdLimit, 0),
            N < CurTimes - HitN;
        (_) -> true
    end,
    RandClassL1 = lists:filter(Fun, RandClassL),
    Fun2 = fun({ClassId, _, _, _}) ->
            MustHitInMTimes = recruit_holiday_data:must_hit_in_m_times(ClassId),
            MustHitInMTimes =/= 0 andalso MustHitInMTimes =:= CurTimes
    end,
    MustHitRandClass = lists:filter(Fun2, RandClassL1),
    {ClassId, RandType, _, _} =
        case MustHitRandClass of
            [_ | _] -> util:rand_list(MustHitRandClass, 3);
            _ -> util:rand_list(RandClassL1, 3)
        end,
    ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= ClassId],
    DoList = case ClassL of
                 [_ | _] -> ClassL;
                 _ -> [RandCfg || RandCfg = #{class_id := CfgClassId} <- GroupRandL, CfgClassId =:= ClassId]
             end,
    case maps_util:rand(DoList, weight) of
        Cfg = #{id := Id, num := Num, bid := Bid} ->
            IsNotice = maps:get(is_notice, Cfg, 0),
            Rewards = maps:get(rewards, Args, []),
            IsBest = util:if_true(recruit_holiday_data:is_best(ClassId) =:= 1, 1, maps:get(is_best, Args, 0)),
            DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true, is_best => IsBest}};
        _ ->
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
check_cond(Role = #role{partner_bag = #partner_bag{num = Num, partner_list = List}}, Times) ->
    NewNum = Num + partner:get_bag_num(Role),
    case NewNum >= length(List) + Times of
        true ->
            case Times =:= 1 orelse Times =:= 10 of
                true ->
                    case holiday_lib:get_open_holiday(Role, [?hd_3019_func_recruit, ?hd_93019_func_recruit, ?hd_993019_func_recruit]) of
                        #holiday{camp_id = CampId, title = HolidayName, bid = HolidayBid} ->
                            GroupId =  recruit_holiday_data:get_camp_group(CampId),
                            case recruit_holiday_data:get_group(GroupId) of
                                Data when is_map(Data) ->
                                    NewData = Data#{camp_id => CampId, holiday_name => HolidayName, holiday_bid => HolidayBid},
                                    {ok, NewData};
                                _ ->
                                    {false, ?T("召唤库不存在")}
                            end;
                        _ ->
                            {false, ?T("活动暂未开启")}
                    end;
                _ ->
                    {false, ?T("召唤次数有误")}
            end;
        _ ->
            {false, ?T("英雄背包已满, 不能召唤英雄")}
    end.

%% @doc 指定卡池的随机过程信息
stats(CampId, #role{m_recruit = #m_recruit{holiday_list = List}}) ->
    case lists:keyfind(CampId, #holiday_info.camp_id, List) of
        #holiday_info{stats = Stats} -> Stats;
        _ ->                   % 使用的Key最好都在这里初始化
            #{
                one_draw_times => 0               % 单抽次数
                ,draw_times => 0                  % 历史总召唤次数
                ,reward => []                     % 已领取奖励
            }
    end.

%% @doc 更新指定卡池的随机过程信息
update_stats(CampId, Stats, Role = #role{m_recruit = MRecruit = #m_recruit{holiday_list = List}}) ->
    case lists:keyfind(CampId, #holiday_info.camp_id, List) of
        Info = #holiday_info{} ->
            NewList = lists:keystore(CampId, #holiday_info.camp_id, List, Info#holiday_info{stats = Stats}),
            Role#role{m_recruit = MRecruit#m_recruit{holiday_list = NewList}};
        false ->
            Role#role{m_recruit = MRecruit#m_recruit{holiday_list = [#holiday_info{camp_id = CampId, stats = Stats} | List]}}
    end.

%% @doc 召唤限制信息
limit_info(Key) ->
    case recruit_mgr:lookup_holiday(Key) of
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
    ClassLimit = maps:get(ClassId, Info, #{}),
    NewInfo = Info#{Id => IdLimit#{last_hit_n => Times}, ClassId => ClassLimit#{last_hit_n => Times}},
    LimitInfo#recruit_limit{info = NewInfo};
update_limit_info(_DrawOut, _Times, LimitInfo) -> LimitInfo.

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

set_broadcast_timer(Role, PartnerBids = [_ | _], Name, _HolidayBid) -> % 大概4s一个特效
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
            Msg = color:msg(?T("冒险家~ts在~ts中获得~ts，简直欧皇附体！~ts"), [{role, Role#role.name}, {role_name, Name}, PtnMsg, {href, {?click_type_recruit_holiday, deep_green, [], ?T("【我要召唤】")}}]),
            Timeout = length(PartnerBids) * 4 * 1000,
            BroadTimer = #timer{id = {recruit_broadcast, date:unixtime()}, timeout = Timeout, m = ?MODULE, f = broadcast, a = [Msg]},
            role_timer:set(BroadTimer, Role)
    end;
set_broadcast_timer(Role, _, _, _) ->
    Role.

%% @doc 推送基础
-spec push_base(#role{}) -> ok.
push_base(Role = #role{id = RoleId}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3019_func_recruit, ?hd_93019_func_recruit, ?hd_993019_func_recruit]) of
        #holiday{camp_id = CampId, start_time = StartTime, end_time = EndTime} ->
            Stats = stats(CampId, Role),
            GetReward = maps:get(reward, Stats, []),
            DrawTimes = maps:get(draw_times, Stats, 0),
            IsFree = var:get_var(Role, day, ?var_day_holiday_recruit_free_count, 0),
            CoolTimes = util:if_true(IsFree < 1, 0, date:unixtime() + date:next_diff({0,0,0})),
            GroupId =  recruit_holiday_data:get_camp_group(CampId),
            RandList = recruit_holiday_data:group_items(GroupId),
            Fun = fun(#{hit_must_every_m_times := N}) when N > 0 -> true;
                (_) -> false
            end,
            NewRandList = lists:filter(Fun, RandList),
            #recruit_limit{info = LimitInfo} = limit_info({RoleId, CampId}),
            {ItemBid, ItemNum, RestMustN} =
                case NewRandList of
                    [#{id := Id, bid := Bid, num := Num, hit_must_every_m_times := N} | _] ->
                        IdLimit = maps:get(Id, LimitInfo, #{}),
                        HitN = maps:get(last_hit_n, IdLimit, 0),
                        Rest = N - (DrawTimes - HitN),
                        {Bid, Num, Rest};
                    _ ->
                        {0, 0, 0}
                end,
            sys_conn:pack_send(23216, {CampId, CoolTimes, DrawTimes, StartTime, EndTime, ItemBid, ItemNum, RestMustN, GetReward}),
            ok;
        _ ->
            ok
    end.

%% @doc 领取奖励
-spec take_reward(#role{}) -> {ok, #role{}} | {false, bitstring()}.
take_reward(Role) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3019_func_recruit, ?hd_93019_func_recruit, ?hd_993019_func_recruit]) of
        #holiday{camp_id = CampId, title = HolidayName} ->
            case recruit_holiday_data:get_reward(CampId) of
                RewardList when is_list(RewardList) ->
                    Stats = stats(CampId, Role),
                    HadGetReward = maps:get(reward, Stats, []),
                    DrawTimes = maps:get(draw_times, Stats, 0),
                    CanGetReward = [{Id, Reward}  || {Id, LimitTimes, Reward} <- RewardList, DrawTimes >= LimitTimes, lists:member(Id, HadGetReward) == false],
                    case CanGetReward of
                        [_ | _] ->
                            Fun = fun({IdT, RewardT}, {IdL, RewardL}) ->
                                    {[IdT|IdL], RewardT ++ RewardL}
                                end,
                            {NewIds, AllReward} = lists:foldl(Fun, {[], []}, CanGetReward),
                            GL = format:val_to_gain(AllReward, recruit_hd_ext),
                            case role_gain:do_notice(Role, GL) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole} ->
                                    NewStats = Stats#{reward => NewIds ++ HadGetReward},
                                    NewRole = update_stats(CampId, NewStats, NRole),
                                    log:log_gain(GL, Role, NewRole, util:fbin(?T("运营活动_~ts"), [HolidayName]), util:fbin("领取额外奖励Id:~w，当前次数:~w", [NewIds, DrawTimes])),
                                    push_base(NewRole),
                                    {ok, NewRole}
                            end;
                        _ ->
                            {false, ?T("暂无可领取奖励")}
                    end;
                _ ->
                    {false, ?T("奖励不存在")}
            end;
        _ ->
            {false, ?T("活动暂未开启")}
    end.

%% @doc 一键试玩
-spec trial_partner(pos_integer(), #role{}) -> ok | {false, binary()}.
trial_partner(Bid, Role) ->
    {MyBaseId, EnemyBaseId, MySpriteLev, MySpriteBreakLev, MySprites, EnemySpriteLev, EnemySpriteBreakLev, EnemySprites} = if
       Bid == 1 ->
           {charge_data:get_const(first_charge_invade_id), charge_data:get_const(first_charge_defend_id), 0, 0, [], 0, 0 ,[]};
       Bid == 2 ->
           {welfare_data:get_constant(invade_id), welfare_data:get_constant(defend_id), 0, 0, [], 0, 0 ,[]};
       Bid =:= 3 ->     %% 新版回归活动-回归抽奖预览
           {holiday_return_new_data:get_const(invade_id), holiday_return_new_data:get_const(defend_id), 0, 0, [], 0, 0 ,[]};
       Bid == 4 ->
           {charge_data:get_const(first_charge_invade_new_id), charge_data:get_const(first_charge_defend_new_id), 0, 0, [], 0, 0 ,[]};
       true ->
           case holiday_lib:get_open_holiday(Bid) of
               #holiday{reward = [{MyBaseIdT, EnemyBaseIdT}]} ->
                   {MyBaseIdT, EnemyBaseIdT, 0, 0, [], 0, 0 ,[]};
               #holiday{tbid = ?hd_1032_charge_skin, reward = [{MyBaseIdT, EnemyBaseIdT, _, _, _, _}]} ->
                   {MyBaseIdT, EnemyBaseIdT, 0, 0, [], 0, 0 ,[]};
               #holiday{tbid = ?hd_1046_rmb_charge_skin_special, reward = [{MyBaseIdT, EnemyBaseIdT, _, _, _, _}]} ->
                   {MyBaseIdT, EnemyBaseIdT, 0, 0, [], 0, 0 ,[]};
               #holiday{tbid = ?hd_3041_func_sprite_lottery, reward = [{MyBaseIdT, EnemyBaseIdT, MySpriteLevT, MySpriteBreakLevT, MySpritesT, EnemySpriteLevT, EnemySpriteBreakLevT, EnemySpritesT}]} ->
                   {MyBaseIdT, EnemyBaseIdT, MySpriteLevT, MySpriteBreakLevT, MySpritesT, EnemySpriteLevT, EnemySpriteBreakLevT, EnemySpritesT};
               #holiday{tbid = ?hd_1053_new_charge_sale, reward = [_, {MyBaseIdT, EnemyBaseIdT}]} ->
                   {MyBaseIdT, EnemyBaseIdT, 0, 0, [], 0, 0 ,[]};
               _ ->
                   {false, false, 0, 0, [], 0, 0 ,[]}
           end
    end,
    case {MyBaseId, EnemyBaseId} of
        {false, false} ->
            ?ERR("[~ts]活动[Bid:~w]试玩配置有误", [Role#role.name, Bid]),
            {false, ?T("试玩配置有误")};
        {undefined, undefined} ->
            ?ERR("[~ts]活动[Bid:~w]试玩配置有误", [Role#role.name, Bid]),
            {false, ?T("战斗预览配置有误")};
        {MyBaseId, EnemyBaseId} ->
            AtkGroup = sprite_tree:gen_robot_fight_object(MySpriteLev, MySpriteBreakLev, MySprites) ++ attackers(Role, MyBaseId),
            [DefGroup1|_] = defenders(Role, EnemyBaseId),
            DefGroup = sprite_tree:gen_robot_fight_object(EnemySpriteLev, EnemySpriteBreakLev, EnemySprites) ++ DefGroup1,
            CombatMap = unit_data:get_combat_map(EnemyBaseId),
%%            ValidPos = [{Pos, MonBid} || #fight_object{pos = Pos, object_bid = MonBid} <- AtkGroup],
            #unit_data{name = ActName, formation = {AFormationType, AFormationLev}} = unit_data:get(MyBaseId),
            #unit_data{name = TarName, formation = {BFormationType, BFormationLev}} = unit_data:get(EnemyBaseId),
            Args = #{
                ext_args => [{is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                ,actor_role_name => ActName
                ,target_role_name => TarName
                ,combat_map => CombatMap
            },
%%            Args = #{ext_args => [{is_show_panel, false}], combat_map => CombatMap},
            case combat_lib:start_combat(Role#role{is_auto = ?false}, ?COMBAT_TYPE_DIAL_PARTNER, AtkGroup, [DefGroup], Args) of
                {ok, _Pid} ->
                    ok;
                {false, Msg} ->
                    {false, Msg};
                Err ->
                    ?ERR("[~ts]发起战斗失败[Err:~w]", [Role#role.name, Err]),
                    {false, ?T("发起战斗失败")}
            end
    end.

%% @doc 进攻方参战者
attackers(#role{lev = Lev, id = Rid, pid = Pid}, UnitBaseId) ->
    List = unit_monster:gen_fight_objects(Lev, UnitBaseId),
    case [[Obj#fight_object{owner_id = Rid, master_pid = Pid, master_id = Rid} || Obj <- SubList] || SubList <- List] of
        [Objs] -> Objs;
        _ -> []
    end.
%% @doc 敌方参战者
defenders(#role{lev = Lev}, UnitBaseId) ->
    unit_monster:gen_fight_objects(Lev, UnitBaseId).

%% GM命令测试远航刷新
gm_test_refresh(Role, _CampId, _Times, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role, CampId, Times, Num, Result) ->
    GroupId = recruit_holiday_data:get_camp_group(CampId),
    GroupData = recruit_holiday_data:get_group(GroupId),
    Stats = stats(CampId, Role),
    Args = #{stats => Stats, draw_type => Times},
    Fun = fun(#{id := Bid}, BidL) ->
        {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
        NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
        NewBidL
    end,
    case do_draw_process(Role, GroupData#{camp_id => CampId}, Times, Args) of
        {ok, Rewards, NewArgs} ->
            NewResult = lists:foldl(Fun, Result, Rewards),
            NewLimitInfo = maps:get(limit_info, NewArgs),
            NewStats = maps:get(stats, NewArgs),
            UpdateRole = update_stats(CampId, NewStats, Role),
            recruit_mgr:save_holiday(NewLimitInfo),
            gm_test_refresh(UpdateRole, CampId, Times, Num-1, NewResult);
        _ ->
            {false, ?T("由于报错测试中断")}
    end.
