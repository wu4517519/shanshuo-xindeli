%%----------------------------------------------------
%% 精灵抽奖活动
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(sprite_lottery).

%% API
-export([
        draw/3
        ,broadcast/2
        ,take_reward/2
        ,push_base/1
        ,gm_test_refresh/4
        ,set_lucky_sprites/2
        ,add_lucky_pro/2
        ,get_quality/1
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
    case check_cond(Role, Times, CostType) of
        {ok, Data} ->
            do_draw(Role, Data, Times, CostType);
        {false, Msg} ->
            {false, Msg}
    end.

do_draw(Role, GroupData, Times, ?recruit_cost_type_free) ->
    FreeTimes = var:get_var(Role, day, ?var_day_holiday_sprite_lottery_count, 0),
    case FreeTimes < 1 of
        true ->
            case draw_process(Role, GroupData, Times, []) of
                {ok, DrawRole} ->
                    NewRole = var:set_var(DrawRole, day, ?var_day_holiday_sprite_lottery_count, 1),
                    push_base(NewRole),
                    log:save(join, {NewRole, ?LS("产出类玩法"), ?LS("精灵抽奖")}),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("免费次数已用尽")}
    end;
do_draw(Role, GroupData, Times, CostType) ->
    {LossItems, GainItems} = calc_gl(Times, CostType, GroupData),
    Loss = format:val_to_loss(LossItems, sprite_lottery),
    case Loss of
        [_ | _] ->
            Gains = format:val_to_gain(GainItems, sprite_lottery),
            GL = Loss ++ Gains,
            case draw_process(Role, GroupData, Times, GL) of
                {ok, NewRole} ->
                    log:save(join, {NewRole, ?LS("产出类玩法"), ?LS("精灵抽奖")}),
                    DayCount = var:get_var(NewRole, day, ?var_day_sprite_lottery_all_count, 0),
                    NewCount = case CostType of
                                   ?recruit_cost_type_gold ->
                                       Times + DayCount;
                                   _ ->
                                       DayCount
                               end,
                    NewRole2 = var:set_var(NewRole, day, ?var_day_sprite_lottery_all_count, NewCount),
                    push_base(NewRole2),
                    {ok, NewRole2};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]精灵抽奖消耗有误Times:~w, CostType:~w, Data:~w", [Role#role.name, Times, CostType, GroupData]),
            {false, ?T("抽奖消耗有误，无法抽奖")}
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
    notice:broadcast(rumor_left_top, Msg),
    ok.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 召唤过程
draw_process(Role, GroupData = #{name := Name, camp_id := CampId, group_id := GroupId}, Times, GL) ->
    Stats = stats(CampId, Role),
    Args = #{stats => Stats, draw_type => Times},
    case role_gain:do(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
        {ok, LossRole, _} ->
            case do_draw_process(LossRole, GroupData, Times, Args) of
                {ok, Rewards, NewArgs} ->
                    put(draw_sprites, []),
                    RewardArgs = split_rewards(Rewards, LossRole, #{}),
                    Items = maps:get(items, RewardArgs, []),
                    NoticeL = maps:get(notice, RewardArgs, []),
                    Gains = format:val_to_gain(Items, sprite_lottery),
                    HolidayName = ?T("精灵抽奖"),
%%                    ?DEBUG("[~ts]活动召唤获得[Times:~w, Rewards:~w, Stats:~w]", [LossRole#role.name, Times, RewardArgs, maps:get(stats, NewArgs)]),
                    case role_gain:do(LossRole, Gains) of
                        {ok, NRole} ->
                            NewLimitInfo = maps:get(limit_info, NewArgs),
                            NewStats = maps:get(stats, NewArgs),
                            UpdateRole = update_stats(CampId, NewStats, NRole),
                            NewRole = set_broadcast_timer(UpdateRole, NoticeL, HolidayName),
                            SpritesBids = case erase(draw_sprites) of
                                                  Temp when is_list(Temp) -> Temp;
                                                  _ -> []
                                              end,
                            role:pack_send(NewRole, 26553, {GroupId, Times, Items, SpritesBids}),
                            recruit_mgr:save_holiday_sprite(NewLimitInfo),
                            log:log_gain(GL ++ Gains, Role, NewRole, util:fbin(?T("运营活动_~ts"), [HolidayName]), util:fbin("抽奖[类型:~ts, 抽奖获得:~w]", [Name, RewardArgs])),
                            NewRole1 = role_trigger:fire([#evt_sprite_lottery{count = Times}, #evt_appoint_sprite{bids = SpritesBids}], NewRole),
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
            ?ERR("[~ts]抽奖消耗不足，无法进行抽奖:~w", [Role#role.name, Err]),
            {false, ?T("抽奖消耗不足，无法进行抽奖")}
    end.

%% @doc 召唤抽取过程
do_draw_process(Role = #role{id = RoleId, m_recruit = #m_recruit{lucky_sprites = LuckyIds}}, GroupData = #{group_id := GroupId, camp_id := CampId}, Times, Args) ->
    RandListT = holiday_sprite_lottery_data:group_items(GroupId),
    RandList = add_lucky_pro(RandListT, LuckyIds),
    ?DEBUG("~ts 十连抽概率:~w", [Role#role.name, [{Id, Weight, SeriesWeight} || #{id := Id, weight := Weight, series_must_weight := SeriesWeight} <- RandList, SeriesWeight > 0]]),
    LimitInfo = limit_info({RoleId, CampId}),
    case recruit_mgr:call({add_sprite, CampId, Times}) of
        {OldServerTimes, _NewServerTimes} ->
            case draw_times(Role, Times, GroupData, RandList, Args#{limit_info => LimitInfo, old_server => OldServerTimes + 1}) of
                {ok, NewArgs} ->
                    Rewards = maps:get(rewards, NewArgs),
                    {ok, Rewards, NewArgs};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("暂时无法抽奖，请稍后重试")}
    end.

%% @doc 次数循环
draw_times(Role, Times, GroupData, RandList, Args = #{stats := Stats, limit_info := LimitInfo}) when Times > 0 ->
    DrawTimes = maps:get(draw_times, Stats, 0),
    CurDrawTimes = DrawTimes + 1,
    AwardDrawTimes = maps:get(award_draw_times, Stats, 0),
    NewAwardDrawTimes = AwardDrawTimes + 1,
    OldServerTimes = maps:get(old_server, Args, 1),
    Steps = [server_hit, is_first, hit_must_every_m_times, must_ten_serise, must_not_in_m_times, hit_must_not_after_m_times, weight],
    case draw_steps(Steps, CurDrawTimes, GroupData, RandList, Role, Args) of
        {ok, NewArgs} ->
            NStats = maps:get(stats, NewArgs),
            NewStats = NStats#{draw_times => CurDrawTimes, award_draw_times => NewAwardDrawTimes},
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
    ServerRandClassL = holiday_sprite_lottery_data:server_must_class(GroupId),
    case [ClassData  || ClassData =  {_, _, HitInSerTimes} <- ServerRandClassL, HitInSerTimes =/= 0, OldServerTimes rem HitInSerTimes =:= 0] of
        [] ->
            {ok, Args};
        [{ClassId, _, _} | _] ->
            ClassL = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= ClassId],
            case maps_util:rand(ClassL, weight) of
                Cfg = #{id := Id, num := Num, bid := Bid} ->
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    RandType = holiday_sprite_lottery_data:class_type(ClassId),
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
                    RandType = holiday_sprite_lottery_data:class_type(FirstClassId),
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
                    RandType = holiday_sprite_lottery_data:class_type(ClassId),
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                    NewArgs = Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true},
                    {ok, NewArgs};
                Err ->
                    ?ERR("[~ts]每X次连抽没有可以[~w]必出精灵:~w", [Role#role.name, {NewRandList, GroupId}, Err]),
                    {false, ?T("没有必出的精灵")}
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
                    ?DEBUG("~ts 十连抽概率:~w", [Role#role.name, [{Id, SeriesWeight} || #{id := Id, series_must_weight := SeriesWeight} <- RandList, SeriesWeight > 0]]),
                    RandType = holiday_sprite_lottery_data:class_type(ClassId),
                    IsNotice = maps:get(is_notice, Cfg, 0),
                    Rewards = maps:get(rewards, Args, []),
                    DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                    NewArgs = Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true},
                    {ok, NewArgs};
                Err ->
                    ?ERR("[~ts]5连抽没有可以[~w]必出精灵:~w", [Role#role.name, {DrawType, GroupId}, Err]),
                    {false, ?T("没有必出的精灵")}
            end;
        _ ->
            {ok, Args}
    end;
draw_steps(weight, CurTimes, #{group_id := GroupId}, RandList, Role = #role{m_recruit = #m_recruit{lucky_sprites = LuckyIds}}, Args = #{limit_info := #recruit_limit{info = LimitInfo}}) -> % 按权重抽取
    RandClassL = holiday_sprite_lottery_data:rand_class(GroupId),
    GroupRandLT = holiday_sprite_lottery_data:group_items(GroupId),
    GroupRandL = add_lucky_pro(GroupRandLT, LuckyIds),

    Fun = fun({ClassId, _, _, N}) when N > 0 ->
            IdLimit = maps:get({class, ClassId}, LimitInfo, #{}),
            HitN = maps:get(last_hit_n, IdLimit, 0),
            N < CurTimes - HitN;
        (_) -> true
    end,
    RandClassL1 = lists:filter(Fun, RandClassL),
    Fun2 = fun({ClassId, _, _, _}) ->
            MustHitInMTimes = holiday_sprite_lottery_data:must_hit_in_m_times(ClassId),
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
            IsBest = util:if_true(holiday_sprite_lottery_data:is_best(ClassId) =:= 1, 1, maps:get(is_best, Args, 0)),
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

add_lucky_pro(DoList, []) -> DoList;
add_lucky_pro(DoList, LuckyIds) ->
    AddPro = holiday_sprite_lottery_data:get_const(lucky_sprite_add_pro), %% 幸运精灵可增加的权重
    AllLength = length([BidT || #{bid := BidT} <- DoList, get_quality(BidT) >= 4]),
    case [util:ceil(Weight * max(0, AddPro - 1000) * 0.001) || #{bid := BidT, weight := Weight} <- DoList, lists:member(BidT, LuckyIds)] of
        Temp = [_|_] when AllLength > length(Temp)->
            AllAddPro = lists:sum(Temp),
            DelPro = util:ceil(AllAddPro/(AllLength - length(Temp))),
            Fun = fun(Data = #{bid := BidT, weight := Weight}, Acc) ->
                case item_data:get(BidT) of
                    #item_base{quality = QualityT} when QualityT >= 4 ->
                        case lists:member(BidT, LuckyIds) of
                            true ->
                                NewData = Data#{weight => util:ceil(Weight * AddPro * 0.001)},
                                [NewData | Acc];
                            _ ->
                                NewData = Data#{weight => max(0, Weight - DelPro)},
                                [NewData | Acc]
                        end;
                    _ ->
                        [Data | Acc]
                end
            end,
            DoList1 = lists:foldl(Fun, [], DoList),
            add_lucky_ten_must_pro(DoList1, LuckyIds);
        _ ->
            DoList
    end.
add_lucky_ten_must_pro(DoList, []) -> DoList;
add_lucky_ten_must_pro(DoList, LuckyIds) ->
    AddPro = holiday_sprite_lottery_data:get_const(lucky_sprite_add_pro), %% 幸运精灵可增加的权重
    AllLength = length([BidT || #{bid := BidT} <- DoList, get_quality(BidT) >= 4]),
    case [util:ceil(util:abs(Weight - Weight * AddPro * 0.001)) || #{bid := BidT, series_must_weight := Weight} <- DoList, lists:member(BidT, LuckyIds)] of
        Temp = [_|_] when AllLength > length(Temp)->
            AllAddPro = lists:sum(Temp),
            DelPro = util:ceil(AllAddPro/(AllLength - length(Temp))),
            Fun = fun(Data = #{bid := BidT, series_must_weight := Weight}, Acc) ->
                 case item_data:get(BidT) of
                     #item_base{quality = QualityT} when QualityT >= 4 ->
                         case lists:member(BidT, LuckyIds) of
                             true ->
                                 NewData = Data#{series_must_weight => util:ceil(Weight * AddPro * 0.001)},
                                 [NewData | Acc];
                             _ ->
                                 NewData = Data#{series_must_weight => max(0, Weight - DelPro)},
                                 [NewData | Acc]
                         end;
                     _ ->
                         [Data | Acc]
                 end
            end,
            lists:foldl(Fun, [], DoList);
        _ ->
            DoList
    end.
get_quality(ItemId) ->
    case  item_data:get(ItemId) of
        #item_base{quality = QualityT} -> QualityT;
        _ -> 0
    end.

%% @doc 检查召唤条件
check_cond(Role = #role{p_bag = #package{free_cell = FreeCell}}, Times, CostType) ->
    RestLength = length(FreeCell),
    case RestLength >= Times of
        true ->
            case Times =:= 1 orelse Times =:= 10 of
                true ->
                    DayCount = var:get_var(Role, day, ?var_day_sprite_lottery_all_count, 0),
                    MaxCount = holiday_sprite_lottery_data:get_const(sprite_lottery_daily_limit),
                    case (DayCount + Times) > MaxCount of
                        true when CostType == ?recruit_cost_type_gold ->
                            {false, ?T("今日钻石召唤已达上限!")};
                        _ ->
                            CampId = 0,
                            GroupId =  holiday_sprite_lottery_data:get_camp_group(CampId),
                            case holiday_sprite_lottery_data:get_group(GroupId) of
                                Data when is_map(Data) ->
                                    NewData = Data#{camp_id => CampId},
                                    {ok, NewData};
                                _ ->
                                    {false, ?T("抽奖库不存在")}
                            end
                    end;
                _ ->
                    {false, ?T("抽奖次数有误")}
            end;
        _ ->
            {false, ?T("背包已满, 不能继续抽奖")}
    end.

%% @doc 指定卡池的随机过程信息
stats(CampId, #role{m_recruit = #m_recruit{holiday_sprite_lottery_list = List}}) ->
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
update_stats(CampId, Stats, Role = #role{m_recruit = MRecruit = #m_recruit{holiday_sprite_lottery_list = List}}) ->
    case lists:keyfind(CampId, #holiday_info.camp_id, List) of
        Info = #holiday_info{} ->
            NewList = lists:keystore(CampId, #holiday_info.camp_id, List, Info#holiday_info{stats = Stats}),
            Role#role{m_recruit = MRecruit#m_recruit{holiday_sprite_lottery_list = NewList}};
        false ->
            Role#role{m_recruit = MRecruit#m_recruit{holiday_sprite_lottery_list = [#holiday_info{camp_id = CampId, stats = Stats} | List]}}
    end.

%% @doc 召唤限制信息
limit_info(Key) ->
    case recruit_mgr:lookup_holiday_sprite(Key) of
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

%% @doc 拆分奖励
split_rewards([], _Role, Args) -> Args;
split_rewards([Cfg = #{rand_type := ?recruit_rand_type_partner, bid := Bid, num := Num} | T], Role, Args) ->
    IsNotice = maps:get(is_notice, Cfg, 0),
    NoticeL = maps:get(notice, Args, []),
    case Num > 1 of
        true -> ?INFO("[~ts]抽中了多个精灵道具:~w，只处理1个的情况", [Role#role.name, Cfg]);
        _ -> ok
    end,
    NewArgs =
        case item_data:get(Bid) of
            #item_base{quality = Quality,eqm_jie = Jie} ->
                Sprites = util:get(draw_sprites, []),
                put(draw_sprites, [{Bid, Quality, Jie} | Sprites]),
                PtnBids = maps:get(partner_bids, Args, []),
                Items = maps:get(items, Args, []),
                NewItems = [{Bid, 1} | Items],
                NewNoticeL = util:if_true(IsNotice =:= 1, [{Bid, Quality}| NoticeL], NoticeL),
                Args#{items => NewItems, partner_bids => [Bid | PtnBids], notice => NewNoticeL};
            _ ->
                ?ERR("[~ts]拆分未知的抽奖道具奖励[Bid:~w]", [Role#role.name, Bid]),
                Args
        end,
    split_rewards(T, Role, NewArgs);
split_rewards([#{bid := Bid, num := Num} | T], Role, Args) ->
    Items = maps:get(items, Args, []),
    NewItems = [{Bid, Num} | Items],
    split_rewards(T, Role, Args#{items => NewItems}).

set_broadcast_timer(Role, SpritesBids = [_ | _], Name) -> % 大概4s一个特效
    #gain_loss_opts{split_str = SplitStr} = #gain_loss_opts{},
    Fun = fun({Bid, Quality}, Acc) ->
        case item_data:get(Bid) of
            #item_base{quality = Quality} ->
                Msg = util:fbin(?T("橙色精灵~ts"), [color:format({item, Bid})]),
                case Acc of
                    <<>> -> Msg;
                    _ -> <<Acc/binary, SplitStr/binary, Msg/binary>>
                end;
            _ -> Acc
        end
          end,
    PtnMsg = lists:foldl(Fun, <<>>, SpritesBids),
    case PtnMsg of
        <<>> -> Role;
        _ ->
            Msg = color:msg(?T("冒险家~ts在~ts中获得~ts，简直欧皇附体！~ts"), [{role, Role#role.name}, {role_name, Name}, PtnMsg, {href, {?click_type_holiday_sprite_lottery, deep_green, [], ?T("【我要抽奖】")}}]),
            Timeout = length(SpritesBids) * 4 * 1000,
            BroadTimer = #timer{id = {recruit_broadcast, date:unixtime()}, timeout = Timeout, m = ?MODULE, f = broadcast, a = [Msg]},
            role_timer:set(BroadTimer, Role)
    end;
set_broadcast_timer(Role, _, _) ->
    Role.

%% @doc 推送基础
-spec push_base(#role{}) -> ok.
push_base(Role = #role{m_recruit = #m_recruit{lucky_sprites = LuckySprites}}) ->
    CampId = 0,
    Stats = stats(CampId, Role),
    GetReward = maps:get(reward, Stats, []),
    DrawTimes = maps:get(award_draw_times, Stats, 0),
    IsFree = var:get_var(Role, day, ?var_day_holiday_sprite_lottery_count, 0),
    CoolTimes = util:if_true(IsFree < 1, 0, date:unixtime() + date:next_diff({0,0,0})),
    DayCount = var:get_var(Role, day, ?var_day_sprite_lottery_all_count, 0),
    sys_conn:pack_send(26550, {CampId, CoolTimes, DrawTimes, GetReward, LuckySprites, DayCount}),
    ok.

%% @doc 领取奖励
-spec take_reward(#role{}, integer()) -> {ok, #role{}} | {false, bitstring()}.
take_reward(Role, RewardId) ->
    CampId = 0,
    case holiday_sprite_lottery_data:get_reward(CampId) of
        RewardList when is_list(RewardList) ->
            Stats = stats(CampId, Role),
            HadGetReward = maps:get(reward, Stats, []),
            DrawTimes = maps:get(award_draw_times, Stats, 0),
            CanGetReward = [{Id, Reward}  || {Id, LimitTimes, Reward} <- RewardList, DrawTimes >= LimitTimes, lists:member(Id, HadGetReward) == false],
            case lists:keyfind(RewardId, 1, CanGetReward) of
                {RewardId, Award} ->
                    GL = format:val_to_gain(Award, sprite_lottery_award),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, NRole} ->
                            MaxTimes = lists:max([LimitTimes || {_, LimitTimes, _} <- RewardList]),
                            NewStats =
                                case [IdT || {IdT, _, _} <- RewardList, lists:member(IdT, [RewardId | HadGetReward]) == false] of
                                    [] -> Stats#{reward => [], award_draw_times => max(0, (DrawTimes - MaxTimes))};
                                    _ ->
                                        Stats#{reward => [RewardId | HadGetReward]}
                                end,
                            NewRole = update_stats(CampId, NewStats, NRole),
                            log:log_gain(GL, Role, NewRole, ?T("精灵抽奖领取次数奖励"), util:fbin("领取额外奖励Id:~w，当前次数:~w", [RewardId, DrawTimes])),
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
-spec set_lucky_sprites(#role{}, list()) -> {ok, #role{}} | {false, bitstring()}.
set_lucky_sprites(Role = #role{m_recruit = M}, LuckyIds) ->
    LimitNum = holiday_sprite_lottery_data:get_const(lucky_sprite_num), %% 幸运精灵可设置上限
    LimitIds = holiday_sprite_lottery_data:get_const(lucky_sprite_ids), %% 幸运精灵可设置的BID
    AddPro = holiday_sprite_lottery_data:get_const(lucky_sprite_add_pro), %% 幸运精灵可增加的权重
    Num1 = length(LuckyIds),
    Num2 = length([IdT || IdT <- LuckyIds, lists:member(IdT, LimitIds)]),
    case Num1 == length(lists:usort(LuckyIds)) of
        true when Num1 =< LimitNum andalso Num1 == Num2 ->
            NewM = M#m_recruit{lucky_sprites = LuckyIds},
            NewRole = Role#role{m_recruit = NewM},
            push_base(NewRole),
            [do_day_log(IdT, NewRole) || IdT <- LuckyIds],
            {ok, NewRole};
        _ ->
            {false, ?T("参数错误")}
    end.
do_day_log(IdT, Role) ->
    #item_base{name = Name} = item_data:get(IdT),
    Msg = util:fbin("~ts", [Name]),
    log:save(custom, {Role, <<"许愿精灵情况"/utf8>>, [{msg, Msg}]});
do_day_log(_, _Role) -> ok.

%% GM命令测试概率
gm_test_refresh(Role, _Times, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role, Times, Num, Result) ->
    CampId = 0,
    GroupId = holiday_sprite_lottery_data:get_camp_group(CampId),
    GroupData = holiday_sprite_lottery_data:get_group(GroupId),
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
            recruit_mgr:save_holiday_sprite(NewLimitInfo),
            gm_test_refresh(UpdateRole, Times, Num-1, NewResult);
        _ ->
            {false, ?T("由于报错测试中断")}
    end.
