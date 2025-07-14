%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2018, liwl
%%% @doc
%%% 伙伴招募
%%% @end
%%% Created :  14 May 2018 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(recruit_high).

%% API
-export([
        draw/3
        ,broadcast/2
        ,gm_test_refresh/5
        ,calc_all_draw_times/2
        ,open/1
        ,is_open/1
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

-export([gm_reset_group/2]).

%% @doc 重置召唤卡池
-spec gm_reset_group(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
gm_reset_group(Role = #role{m_recruit = MRecruit = #m_recruit{list = List}, id = RoleId}, GroupId) ->
    case recruit_high_data:get_group(GroupId) of
        Cfg when is_map(Cfg) ->
            NewList = lists:keydelete(GroupId, #recruit_info.group_id, List),
            recruit_mgr:delete({RoleId, GroupId}),
            {ok, Role#role{m_recruit = MRecruit#m_recruit{list = NewList, free_cd_end = 0}}};
        _ ->
            {false, "未知的卡池"}
    end.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 召唤
-spec draw(#role{}, integer(), integer()) -> {ok, #role{}} | {false, binary()}.
draw(Role, GroupId, Times) ->
    case check_cond(Role, GroupId, Times) of
        {ok, Data} ->
            do_draw(Role, Data, Times);
        {false, Msg} ->
            {false, Msg}
    end.
do_draw(Role, GroupData, Times) ->
    LossItems = maps:get(item_once, GroupData, []),
    GainItems = maps:get(exchange_once_gain, GroupData, []),
    Loss = format:val_to_loss(LossItems, del_recruit),
    case Loss of
        [_ | _] ->
            Gains = format:val_to_gain(GainItems, make_recruit),
            GL = Loss ++ Gains,
            case draw_process(Role, GroupData, Times, GL) of
                {ok, NewRole} ->
                    log:save(join, {NewRole, ?LS("产出类玩法"), ?LS("先知召唤")}),
                    {ok, NewRole};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]召唤消耗有误Times:~w, Data:~w", [Role#role.name, Times, GroupData]),
            {false, ?T("召唤消耗有误，无法召唤")}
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
draw_process(Role, GroupData = #{name := Name, group_id := GroupId}, Times, GL) ->
    Stats = stats(GroupId, Role),
    AllDrawTimes = calc_all_draw_times(Role, GroupId),
    LastBestTimes = calc_best_draw_times(Role, GroupId),
    Args = #{stats => Stats, draw_type => Times, all_draw_times => AllDrawTimes, last_best_times => LastBestTimes},
    case role_gain:do(Role, GL, #gain_loss_opts{need_notify_fail_item = true}) of
        {ok, LossRole, _} ->
            case do_draw_process(LossRole, GroupData, Times, Args) of
                {ok, Rewards, NewArgs} ->
                    RewardArgs = split_rewards(Rewards, LossRole, #{}),
                    Items = maps:get(items, RewardArgs, []),
                    Gains = format:val_to_gain(Items, make_recruit),
%%                    ?DEBUG("[~ts]召唤获得[Times:~w, Rewards:~w, Stats:~w]", [LossRole#role.name, Times, RewardArgs, maps:get(stats, NewArgs)]),
                    case role_gain:do(LossRole, Gains) of
                        {ok, NRole} ->
                            NewLimitInfo = maps:get(limit_info, NewArgs),
                            NewStats = maps:get(stats, NewArgs),
                            UpdateRole = update_stats(GroupId, NewStats, NRole),
                            recruit_mgr:save(NewLimitInfo),
                            NRole1 = cystal_resonate:fire(UpdateRole),
                            GainItems = maps:get(exchange_once_gain, GroupData, []),
                            sys_conn:pack_send(23213, {GroupId, Items ++ GainItems}),
                            NewRole = case GroupId >= 10000 of
                                          false ->
                                              log:log_gain(GL ++ Gains, Role, NRole1, ?LS("先知召唤"), util:fbin("召唤[类型:~ts, 召唤获得:~w]", [Name, RewardArgs])),
                                              role_trigger:fire([#evt_recruit_high{group = GroupId, count = Times}, #evt_recruit_high_gift{count = Times}], NRole1);
                                          _ ->
                                              log:log_gain(GL ++ Gains, Role, NRole1, ?LS("星象占卜"), util:fbin("召唤[类型:~ts, 召唤获得:~w]", [Name, RewardArgs])),
                                              NRole1
                                      end,
%%                            notice:assets(GL ++ Gains),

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

%% @doc 召唤抽取过程
do_draw_process(Role = #role{id = RoleId}, GroupData = #{group_id := GroupId}, Times, Args) ->
    RandList = recruit_high_data:group_items(GroupId),
    LimitInfo = limit_info({RoleId, GroupId}),
    case draw_times(Role, Times, GroupData, RandList, Args#{limit_info => LimitInfo}) of
        {ok, NewArgs} ->
            Rewards = maps:get(rewards, NewArgs),
            {ok, Rewards, NewArgs};
        {false, Msg} ->
            {false, Msg}
    end.

%% @doc 次数循环
draw_times(Role, Times, GroupData, RandList, Args = #{stats := Stats, limit_info := LimitInfo, all_draw_times := AllDrawTimes}) when Times > 0 ->
    DrawTimes = maps:get(draw_times, Stats, 0),
    CurDrawTimes = DrawTimes + 1,
    Steps = [must_partner, must_not_in_m_times, hit_must_not_after_m_times, weight],
    case draw_steps(Steps, CurDrawTimes, GroupData, RandList, Role, Args#{all_draw_times => AllDrawTimes + 1}) of
        {ok, NewArgs} ->
            NStats = maps:get(stats, NewArgs),
            IsBest = maps:get(is_best, NewArgs, 0),
            NewStats =
                case IsBest =:= ?true of  %% 若是出五星英雄，则记录下此次
                    true -> NStats#{draw_times => CurDrawTimes, last_hit_best => AllDrawTimes + 1, group_last_hit_best => CurDrawTimes};
                    _ -> NStats#{draw_times => CurDrawTimes}
                end,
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
draw_steps(must_partner, CurTimes, #{group_id := GroupId}, RandList, Role, Args) -> % 必出指定库的英雄
    AllDrawTimes = maps:get(all_draw_times, Args, 0),
    LastBestTimes = maps:get(last_best_times, Args, 0),
    AllMustDrawTimes = recruit_high_data:must_type(1), %% 总次数时必出限制
    case lists:member(AllDrawTimes, AllMustDrawTimes) of
        true ->
%%            ?DEBUG("当前组:~w，总次数~w，组次数~w，总必出", [GroupId, AllDrawTimes, CurTimes]),
            case recruit_high_data:group_must({GroupId, AllDrawTimes}) of
                #{class_id := RandClass, is_all := 1} when LastBestTimes =:= 0 ->    %% 随机库ID, 并且之前没有抽到过
                    RandType = 1,
                    DoList = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= RandClass],
                    case maps_util:rand(DoList, weight) of
                        Cfg = #{id := Id, num := Num, bid := Bid} ->
                            IsNotice = maps:get(is_notice, Cfg, 0),
                            Rewards = maps:get(rewards, Args, []),
                            DrawOut = #{id => Id, class_id => RandClass, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}};
                        Err ->
                            ?ERR("[~ts]没有[~w]必出指定库的英雄:~w", [Role#role.name, GroupId, Err]),
                            {false, ?T("没有必出的英雄")}
                    end;
                _ ->
                    {ok, Args}
            end;
        _ ->
%%            ?DEBUG("当前组:~w，总次数~w，组次数~w，组必出", [GroupId, AllDrawTimes, CurTimes]),
            case recruit_high_data:group_must({GroupId, CurTimes}) of
                #{class_id := RandClass, is_all := 0} ->    %% 随机库ID
                    RandType = 1,
                    DoList = [RandCfg || RandCfg = #{class_id := CfgClassId} <- RandList, CfgClassId =:= RandClass],
                    case maps_util:rand(DoList, weight) of
                        Cfg = #{id := Id, num := Num, bid := Bid} ->
                            IsNotice = maps:get(is_notice, Cfg, 0),
                            Rewards = maps:get(rewards, Args, []),
                            DrawOut = #{id => Id, class_id => RandClass, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice},
                            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true}};
                        Err ->
                            ?ERR("[~ts]没有[~w]必出指定库的英雄:~w", [Role#role.name, GroupId, Err]),
                            {false, ?T("没有必出的英雄")}
                    end;
                _ ->
                    {ok, Args}
            end
    end;
draw_steps(weight, CurTimes, GroupData = #{group_id := GroupId}, RandList, _Role, Args = #{stats := Stats, limit_info := #recruit_limit{info = LimitInfo}}) -> % 按权重抽取
    BestHitN = maps:get(group_last_hit_best, Stats, 0),
    MustN = maps:get(must_n, GroupData, 0),
    NotBestHitN = CurTimes - BestHitN,
    IsMustN = util:if_true(NotBestHitN rem MustN =:= 0 andalso NotBestHitN >= MustN, ?true, ?false),
    RandClassL0 = recruit_high_data:rand_class(GroupId),
    GroupRandL = recruit_high_data:group_items(GroupId),
    Fun = fun({ClassId, _, _, _, N}) when N > 0 ->
        IdLimit = maps:get({classid, ClassId}, LimitInfo, #{}),
        HitN = maps:get(last_hit_n, IdLimit, 0),
        util:if_true(HitN =:= 0, true, N < CurTimes - HitN);
        (_) -> true
    end,
    RandClassL = lists:filter(Fun, RandClassL0),
    {ClassId, RandType, _, _, _} = case IsMustN =:= ?true of
                        true -> util:rand_list(RandClassL, 4);
                        _ -> util:rand_list(RandClassL, 3)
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
            IdLimit0 = maps:get(Id, LimitInfo, #{}),
            HitN0 = maps:get(last_hit_n, IdLimit0, 0),
            IsFirst = util:if_true(HitN0 =:= 0, ?true, ?false),
            DrawOut = #{id => Id, class_id => ClassId, bid => Bid, num => Num, rand_type => RandType, is_notice => IsNotice, is_first => IsFirst},
            {ok, Args#{rewards => [DrawOut | Rewards], draw_out => DrawOut, is_break => true, is_best => recruit_high_data:is_best(ClassId)}};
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
check_cond(#role{m_vip = #m_vip{lev = VipLev}}, GroupId, Times) ->
    case GroupId < 10000 orelse VipLev >= recruit_high_data:get_const(recruit_vip) of
        true ->
            case recruit_high_data:get_group(GroupId) of
                Data = #{draw_list := DrawL} ->
                    case lists:member(Times, DrawL) of
                        true ->
                            {ok, Data};
                        false ->
                            {false, ?T("召唤次数有误")}
                    end;
                _ ->
                    {false, ?T("未知的卡池")}
            end;
        _ ->
            {false, util:fbin("需要达到VIP~w才可召唤", [recruit_high_data:get_const(recruit_vip)])}
    end.


%% @doc 指定卡池的随机过程信息
stats(GroupId, #role{m_recruit = #m_recruit{list = List}}) ->
    case lists:keyfind(GroupId, #recruit_info.group_id, List) of
        #recruit_info{stats = Stats} -> Stats;
        _ ->                   % 使用的Key最好都在这里初始化
            #{
                draw_times => 0                  % 历史总召唤次数
                ,last_hit_best => 0              % 上次抽中5星英雄时，抽的总次数
            }
    end.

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
            },
            #recruit_limit{key = Key, info = Info}
    end.

%% @doc 更新限制信息
update_limit_info(#{id := Id, class_id := ClassId}, Times, LimitInfo = #recruit_limit{info = Info}) when Id > 0 ->
    ClassKey = {classid, ClassId},
    IdLimit = maps:get(Id, Info, #{}),
    ClassLimit = maps:get(ClassKey, Info, #{}),
    NewInfo = Info#{Id => IdLimit#{last_hit_n => Times}, ClassKey => ClassLimit#{last_hit_n => Times}},
    LimitInfo#recruit_limit{info = NewInfo};
update_limit_info(_DrawOut, _Times, LimitInfo) -> LimitInfo.

%% 计算召唤总次数
calc_all_draw_times(Role, GroupId) ->
    GroupIds = case GroupId >= 10000 of
                   true ->
                       [Id || Id <- recruit_high_data:group_list(), Id >= 10000];
                   _ ->
                       [Id || Id <- recruit_high_data:group_list(), Id < 10000]
               end,
    calc_all_draw_times(GroupIds, Role, 0).

calc_all_draw_times([], _Role, Acc) ->
    Acc;
calc_all_draw_times([GroupId|Other], Role, Acc) ->
    Stats = stats(GroupId, Role),
    DrawTime = maps:get(draw_times, Stats, 0),
    calc_all_draw_times(Other, Role, DrawTime + Acc).

%% 计算上次召唤5星总次数
calc_best_draw_times(Role, GroupId) ->
    GroupIds = case GroupId >= 10000 of
                   true ->
                       [Id || Id <- recruit_high_data:group_list(), Id >= 10000];
                   _ ->
                       [Id || Id <- recruit_high_data:group_list(), Id < 10000]
               end,
    calc_best_draw_times(GroupIds, Role, 0).

calc_best_draw_times([], _Role, Max) ->
    Max;
calc_best_draw_times([GroupId|Other], Role, Max) ->
    Stats = stats(GroupId, Role),
    DrawTime = maps:get(last_hit_best, Stats, 0),
    NewMax = util:if_true(DrawTime > Max, DrawTime, Max),
    calc_best_draw_times(Other, Role, NewMax).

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

%% GM命令测试概率
gm_test_refresh(Role, _GroupId, _Times, Num, Result) when Num =< 0->
    {Role, Result};
gm_test_refresh(Role, GroupId, _Times, Num, Result) ->
    GroupData = recruit_high_data:get_group(GroupId),
    Stats = stats(GroupId, Role),
    AllDrawTimes = calc_all_draw_times(Role, GroupId),
    LastBestTimes = calc_best_draw_times(Role, GroupId),
    Args = #{stats => Stats, draw_type => 1, all_draw_times => AllDrawTimes, last_best_times => LastBestTimes},
    Fun = fun(#{id := Bid, class_id := ClassId}, {BidL, ClassL}) ->
        {_, Num1} = list_util:keyfind(Bid, 1, BidL, {Bid, 0}),
        {_, Num2} = list_util:keyfind(ClassId, 1, ClassL, {ClassId, 0}),
        NewBidL = lists:keystore(Bid, 1, BidL, {Bid, Num1 + 1}),
        NewClassL = lists:keystore(ClassId, 1, ClassL, {ClassId, Num2 + 1}),
        {NewBidL, NewClassL}
          end,
    case do_draw_process(Role, GroupData, 1, Args) of
        {ok, Rewards, NewArgs} ->
            NewResult = lists:foldl(Fun, Result, Rewards),
            NewLimitInfo = maps:get(limit_info, NewArgs),
            NewStats = maps:get(stats, NewArgs),
            UpdateRole = update_stats(GroupId, NewStats, Role),
            recruit_mgr:save(NewLimitInfo),
            gm_test_refresh(UpdateRole, GroupId, 1, Num-1, NewResult);
        _ ->
            {false, ?T("由于报错测试中断")}
    end.

%% @doc 打开先知水晶请求
-spec open(#role{}) -> {ok, #role{}} | {false, bitstring()}.
open(Role) ->
    NewRole = var:set_var(Role, day, ?var_day_open_recruit_high, ?true),
    is_open(NewRole),
    {ok, NewRole}.

%% @doc 当日是否打开过先知水晶（用于红点）
-spec is_open(#role{}) -> ok.
is_open(Role) ->
    Flag = var:get_var(Role, day, ?var_day_open_recruit_high, ?false),
    sys_conn:pack_send(23235, {Flag, <<>>}),
    ok.
