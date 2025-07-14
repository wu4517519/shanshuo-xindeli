%%----------------------------------------------------
%% 花火大会
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_petard).
-export([
    init/0
    ,login/1
    ,ready/1
    ,apply_timer/1
    ,zero_flush/1
    ,push/1
    ,apply_ref_petard_reward/1
    ,push_fire/2
    ,push_red_packet/1
    ,push_red_packet_broadcast/1
    ,red_packet_info/1
    ,send_notice/1
    ,do_use_petard/3
    ,use_petard/3
    ,get_petard_score_award/2
    ,get_petard_award/4
    ,get_red_packet/2
]).
-export([
    gm_red_past_time/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_petard.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("avatar.hrl").
-include("trigger.hrl").


gm_red_past_time(#role{m_holiday_petard = #m_holiday_petard{red_packet_info = RedInfo}}) ->
    Now = date:unixtime(),
    Fun = fun({Id, _}) ->
        case ets:lookup(petard_red_packet, Id) of
            [RedPacket = #petard_red_packet{} | _] ->
                NewRedPacket = RedPacket#petard_red_packet{end_time = Now -1},
                d_ets_lib:save_d_ets(petard_red_packet, NewRedPacket);
            _ ->
                skip
        end
    end,
    lists:foreach(Fun, RedInfo).


%% @doc 初始化
-spec init() -> #m_holiday_petard{}.
init() -> #m_holiday_petard{}.

-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{camp_id = CampId}}) ->
    NewRole = case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
                  #holiday{camp_id = CampId} ->
                      NRole = set_time(Role),   %% 设置定时器花火大会开始时弹出提示窗口
                      NRole;
                  #holiday{camp_id = NewCampId, end_time = EndTime} ->    %% 新一期活动
                      NewMHolidayPetard = MHolidayPetard#m_holiday_petard{camp_id = NewCampId, end_time = EndTime, get_red_count = 0,
                          send_red_count = 0, send_notice = ?false, must_not_small = [], must_not_big = [],
                          petard_reward = [], red_packet_info = [], get_red_info = []},
                      NRole = Role#role{m_holiday_petard = NewMHolidayPetard},
                      NRole1 = set_time(NRole),   %% 设置定时器花火大会开始时弹出提示窗口
                      NRole2 = item_reward_mail(NRole1),
                      NRole2;
                  _ ->
                      NRole = item_reward_mail(Role),
                      NRole
              end,
    push_red_packet(NewRole),
    {ok, NewRole}.

-spec ready(#role{}) -> {ok, #role{}}.
ready(Role) ->
    push_red_packet(Role),
    {ok, NRole} = send_notice(Role),
    {ok, NRole}.

set_time(Role) ->
    Now = date:unixtime(),
    Time1 = (date:unixtime(zero) + ?hour_s(?petard_start_time) - Now) * 1000,
    Time2 = (date:unixtime(zero) + ?hour_s(24 + ?petard_start_time) - Now) * 1000,
    Time = util:if_true(Time1 > 0, Time1, Time2),
    Timer1 = #timer{id = petard_notice, timeout = Time, times = 1, m = ?MODULE, f = apply_timer, a = []},
    NewRole = role_timer:set(Timer1, Role),
    NewRole.

apply_timer(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{send_notice = Flag}}) ->
    NewRole = case Flag of
                  ?false ->
                      case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
                          #holiday{} ->
                              sys_conn:pack_send(27005, {?true, <<>>}),
                              NewMHolidayPetard = MHolidayPetard#m_holiday_petard{send_notice = ?true},
                              NRole = Role#role{m_holiday_petard = NewMHolidayPetard},
                              NRole1 = set_time(NRole),
                              NRole1;
                          _ ->
                              Role
                      end;
                  _ ->
                      Role
              end,
    {ok, NewRole}.

-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{camp_id = CampId}}) ->
    NewRole = case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
                #holiday{camp_id = CampId} ->
                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{get_red_count = 0, send_red_count = 0 ,send_notice = 0, red_packet_info = []},
                    NRole = Role#role{m_holiday_petard = NewMHolidayPetard},
                    NRole;
                #holiday{camp_id = NewCampId, end_time = EndTime} ->    %% 新一期活动
                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{camp_id = NewCampId, end_time = EndTime, get_red_count = 0,
                        send_red_count = 0, send_notice = ?false, must_not_small = [], must_not_big = [],
                        petard_reward = [], red_packet_info = [], get_red_info = []},
                    NRole = Role#role{m_holiday_petard = NewMHolidayPetard},
                    NRole;
                _ ->
                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{get_red_count = 0, send_red_count = 0 ,send_notice = 0, red_packet_info = []},
                    NRole = Role#role{m_holiday_petard = NewMHolidayPetard},
                    NRole
            end,
    push_red_packet(NewRole),
    {ok, NewRole}.

%% 返回活动道具，清零积分
item_reward_mail(Role = #role{holiday_assets = HolidayAssets}) ->
    
    HolidayAssets1 = lists:keydelete(holiday_petard_data:get_const(petard_score), 1, HolidayAssets),
    Role1 = Role#role{holiday_assets = HolidayAssets1},
    
    {_, MeteorNum} = package:count(by_base_id, ?petard_meteor, Role#role.p_bag),
    {_, FireworkNum} = package:count(by_base_id, ?petard_firework, Role#role.p_bag),
    Expend = [{?petard_meteor, MeteorNum}, {?petard_firework, FireworkNum}],
    Loss = format:val_to_loss(Expend, holiday_petard_item_reward),
    NewRole = case role_gain:do(Role1, Loss) of
                  {ok, NRole} ->
                      log:log_gain(Loss, Role1, NRole, ?LS("花火大会道具返还"), util:fbin(?LS("[{道具id,数量}]:~w"), [Expend])),
                      {MId, MNum} = holiday_petard_data:get_const(meteor_item_reward),
                      {FId, FNum} = holiday_petard_data:get_const(firework_item_reward),
                      MeteorReward = util:if_true(MeteorNum =/= 0, [{MId, MNum * MeteorNum}], []),
                      FireWorkReward = util:if_true(FireworkNum =/= 0, [{FId, FNum * FireworkNum}], []),
                      RewardList = item_lib:merge(MeteorReward, FireWorkReward),
                      case RewardList of
                          [_ | _] ->
                              {Assets, Items} = format:split_assets_items(RewardList),
                              {ok, Role2} = mail:add(NRole, {util:fbin(?T("花火大会道具返还"), []), color:msg(?T("亲爱的冒险者大人：\n这是您在~ts活动尚未使用的流星弹和礼花炮道具的补偿，请查收"), [{green, ?T("花火大会")}]), Assets, Items, ?LS("花火大会道具返还"), ?day_s + date:unixtime()}),
                              Role2;
                          _ ->
                              NRole
                      end;
                  _ ->
                      Role1
              end,
    NewRole.

%% @doc 获取花火大会基础数据
-spec push(#role{}) -> {ok, #role{}, pos_integer(), pos_integer(), pos_integer(), term()}.
push(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{end_time = EndTime, petard_reward = PetardReward}}) ->
    TotalScore = sys_env:get(total_petard_score, 0),
    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
    MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
    NewPetardReward = ref_petard_reward(TotalScore, PetardReward),
    NewRole = Role#role{m_holiday_petard = MHolidayPetard#m_holiday_petard{petard_reward = NewPetardReward}},
    {ok, NewRole, EndTime, TotalScore, MaxScore, NewPetardReward}.

%% @doc 自增后刷新积分和红点
-spec apply_ref_petard_reward(#role{}) -> {ok, #role{}}.
apply_ref_petard_reward(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{end_time = EndTime, petard_reward = PetardReward}}) ->
    TotalScore = sys_env:get(total_petard_score, 0),
    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
    MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
    NewPetardReward = ref_petard_reward(TotalScore, PetardReward),
    NewRole = Role#role{m_holiday_petard = MHolidayPetard#m_holiday_petard{petard_reward = NewPetardReward}},
    holiday:push_bid_can_reward(NewRole, ?hd_93037_func_petard),
    sys_conn:pack_send(27000, {EndTime, TotalScore, MaxScore, NewPetardReward}),
    {ok, NewRole}.

%% @doc 推送烟花特效
-spec push_fire(#role{}, term()) -> ok.
push_fire(#role{id = Rid}, SendRid) ->
    Msg =
        case Rid =:= SendRid of
              true ->
                  <<>>;
              _ ->
                  ?T("有玩家发放了全服红包，请点击主城左下角的红包!")
          end,
    sys_conn:pack_send(27008, {?true, Msg}),
    ok.

%% @doc 推送红包可领情况
-spec push_red_packet(#role{}) -> ok.
push_red_packet(Role = #role{m_holiday_petard =#m_holiday_petard{get_red_count = GetRedCount, get_red_info = GetRedInfo}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
            case GetRedCount < holiday_petard_data:get_const(max_day_get_num) of
                true ->
                    RedPacketList = get_red_packet_list(),
                    Flag = del_take_red(RedPacketList, GetRedInfo),
                    case RedPacketList =/= [] andalso Flag =:= true of
                        true ->
                            sys_conn:pack_send(27004, {2, ?T("有玩家发放了全服红包，请点击主城左下角的红包!")});
                        _ ->
                            sys_conn:pack_send(27004, {1, ?T("无可领取的红包")})
                    end;
                _ ->
                    sys_conn:pack_send(27004, {1, ?T("已超过今日领取上限")})
            end;
        _->
            sys_conn:pack_send(27004, {0, ?T("活动未开启")})
    end,
    ok.

%% 去除不可领的红包
del_take_red(RedPacketList, GetRedInfo) ->
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, #petard_red_packet.id, Acc) of
            Red = #petard_red_packet{} ->
                Acc -- [Red];
            _ ->
                Acc
        end
           end,
    NewRedPacketList = lists:foldl(Fun, RedPacketList, GetRedInfo),
    case NewRedPacketList of
        [_ | _] ->
            true;
        _ ->
            false
    end.

%% @doc 红包传闻信息
-spec push_red_packet_broadcast(#role{}) -> ok.
push_red_packet_broadcast(_Role) ->
    BroadCastList = sys_env:get(red_packet_broadcast, []),
    sys_conn:pack_send(27006, {BroadCastList}),
    ok.

%% @doc 红包界面信息（优先级：自己发的>别人发的，早发>晚发）
-spec red_packet_info(#role{}) -> {ok, #role{}, term(), pos_integer(), pos_integer()}.
red_packet_info(Role = #role{id = Rid, m_holiday_petard = MHolidayPetard = #m_holiday_petard{red_packet_info = RedPacketInfo, get_red_info = GetRedInfo}}) ->
    push_red_packet(Role),  %% 每次领取或者查看红包失败都会重新请求界面信息，此时也刷新红包可领情况
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
    
            RedPacketTakeList = [Info || Info = {_, Status} <-RedPacketInfo, Status =:= ?holiday_red_packet_take ],
            SelfRedPacketList = lists:keysort(#petard_red_packet.start_time, get_self_red_packet_list(Rid)),
            RedPacketActList = lists:keysort(#petard_red_packet.start_time, get_red_packet_list()),
    
            TakeLength = length(RedPacketTakeList),
            MaxTakeLength = holiday_petard_data:get_const(max_day_get_num),
            
            Fun1 = fun(#petard_red_packet{id = Id}, Acc) ->     %% 去除已领过的红包
                case lists:member(Id, GetRedInfo) =:= false of
                    true ->
                        [{Id, ?holiday_red_packet_act} | Acc];
                    _ ->
                        Acc
                end
            end,
            SelfLength = max(0, MaxTakeLength - TakeLength),
            SelfRedPacketInfo = lists:sublist(lists:foldl(Fun1, [], SelfRedPacketList), SelfLength),
            RedPacketActInfo = lists:foldl(Fun1, [], RedPacketActList),
            
            
            Length = max(0, MaxTakeLength - TakeLength - length(SelfRedPacketInfo)),        %% 刷新个数 = 总个数- 已领取个数 - 自己发送的可领取个数
            Fun2 = fun(Red = {Id, _}, Acc) ->
                case lists:keyfind(Id, 1, Acc) of
                    false ->
                        Acc;
                    _ ->
                        Acc -- [Red]
                end
            end,
            RedPacketActInfo1 = lists:sublist(lists:foldl(Fun2, RedPacketActInfo, SelfRedPacketInfo), Length),
    
            NewRedPacketInfo = RedPacketTakeList ++ SelfRedPacketInfo ++ RedPacketActInfo1,
            ReturnInfo = covert_info(NewRedPacketInfo),       %% 转换为返回格式
            NewRole = Role#role{m_holiday_petard = MHolidayPetard#m_holiday_petard{red_packet_info = NewRedPacketInfo}},
            {ok, NewRole, ReturnInfo, TakeLength, MaxTakeLength};
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 转换为返回格式
covert_info(NewRedPacketInfo) ->
    Fun3 = fun({Id, Status}, Acc) ->
        case ets:lookup(petard_red_packet, Id) of
            [#petard_red_packet{msg_id = MsgId, name = Name} | _] ->
                [{Id, MsgId, Name, Status} | Acc];
            _ ->
                Acc
        end
           end,
    ReturnInfo = lists:foldl(Fun3, [], NewRedPacketInfo),       %% 转换为返回格式
    ReturnInfo.

%% 查找可领的红包列表
get_red_packet_list() ->
    Now = date:unixtime(),
    List = ets:match_object(petard_red_packet, #petard_red_packet{is_max = ?false, _ = '_'}),
    Fun = fun(#petard_red_packet{end_time = EndTime}) ->
        EndTime > Now
    end,
    NewList = lists:filter(Fun, List),
    NewList.

%% 查找自己发的可领的红包列表
get_self_red_packet_list(Rid) ->
    Now = date:unixtime(),
    List = ets:match_object(petard_red_packet, #petard_red_packet{is_max = ?false, rid = Rid, _ = '_'}),
    Fun = fun(#petard_red_packet{end_time = EndTime}) ->
        EndTime > Now
          end,
    NewList = lists:filter(Fun, List),
    NewList.

%%%% 当前阶段最大积分 (配置表已修改，这个方法要修改后才能用)
%%get_max_lev_score(TotalScore) ->
%%    List = lists:keysort(2, holiday_petard_data:score_award_list()),
%%    LevScore = do_get_max_lev_score(List, TotalScore, 0),
%%    LevScore.
%%
%%do_get_max_lev_score([], _TotalScore, LevScore) ->
%%    LevScore;
%%do_get_max_lev_score([{_, Score} | Rest], TotalScore, _LevScore) ->
%%    case TotalScore =< Score of
%%        true ->
%%            Score;
%%        _ ->
%%            do_get_max_lev_score(Rest, TotalScore, Score)
%%    end.

%% @doc 是否有弹窗提示（每次登录主动推送）
-spec send_notice(#role{}) -> {ok, #role{}} | {false, binary()}.
send_notice(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{send_notice = Flag}}) ->
    
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
            Now = date:unixtime(),
            StartTime = date:unixtime(zero) + ?hour_s(?petard_start_time),
            EndTime = date:unixtime(zero) + ?hour_s(?petard_end_time),
            case Now >= StartTime andalso Now =< EndTime of
                true when Flag =:= ?false ->
                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{send_notice = ?true},
                    NRole = Role#role{m_holiday_petard = NewMHolidayPetard},
                    sys_conn:pack_send(27005, {?true, <<>>}),
                    {ok, NRole};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

do_use_petard(Role, Id, Num) ->
    Type1 = ?petard_meteor,
    Type2 = ?petard_firework,
    case Id of
        Type1 ->
            use_petard(Role, 1, Num);
        Type2 ->
            Now = date:unixtime(),
            Time1 = date:unixtime(zero) + ?hour_s(?petard_start_time),
            Time2 = date:unixtime(zero) + ?hour_s(?petard_end_time),
            case Now > Time1 andalso Now < Time2 of
                true ->
                    use_petard(Role, 2, Num);
                _ ->
                    {false, ?T("请在19:00-23:00之间使用")}
            end;
        _ ->
            {false, ?T("无法使用该物品")}
    end.

%% @doc 使用烟花
-spec use_petard(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
use_petard(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{end_time = EndTime, must_not_small = MustNotSmall,
    petard_reward = PetardReward}}, 1, Num) ->  %% 小烟花
    
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
            {NewMustNotSmall, RewardList} = get_petard_award(?petard_meteor, MustNotSmall, Num, []),
            Loss = format:val_to_loss([{?petard_meteor, Num}], holiday_petard_meteor_expend),
            Gain = format:val_to_gain(RewardList, holiday_petard_meteor_award),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {ok, NRole} ->
                    case holiday_petard_mgr:call({add_score, ?petard_meteor, Num}) of
                        NewScore when is_integer(NewScore) ->
                            log:log_gain(Loss ++ Gain, Role, NRole, ?LS("花火大会使用烟花"), util:fbin(?LS("烟花id:~w, 数量:~w"), [?petard_meteor, Num])),
                            NewPetardReward = ref_petard_reward(NewScore, PetardReward),
                            BaseMaxScore = holiday_petard_data:get_const(base_max_score),
                            MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
                            NewMHolidayPetard = MHolidayPetard#m_holiday_petard{must_not_small = NewMustNotSmall, petard_reward = NewPetardReward},
                            NewRole = NRole#role{m_holiday_petard = NewMHolidayPetard},
                            sys_conn:pack_send(27000, {EndTime, NewScore, MaxScore, NewPetardReward}),
                            holiday:push_bid_can_reward(NewRole, ?hd_93037_func_petard),
                            NewRole1 = role_trigger:fire([#evt_petard_meteor{count = Num}], NewRole),
                            NewRole2 = role_trigger:fire([#evt_petard_score{count = Num * holiday_petard_data:get_const(meteor_score)}], NewRole1),
                            NewRole3 = role_trigger:fire([#evt_use_petard{count = Num}], NewRole2),
                            {ok, NewRole3, ?false, <<>>};
                        _ ->
                            {false, ?T("物品使用失败！")}
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法使用流星弹")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end;
use_petard(Role = #role{id = Rid, m_holiday_petard = MHolidayPetard = #m_holiday_petard{end_time = EndTime, must_not_big = MustNotBig,
    petard_reward = PetardReward, send_red_count = SendRedCount}}, 2, Num) ->  %% 大烟花
    
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
            DayMaxRedNum = holiday_petard_data:get_const(max_day_send_num),
            {NewMustNotBig, RewardList} = get_petard_award(?petard_firework, MustNotBig, Num, []),
            Loss = format:val_to_loss([{?petard_firework, Num}], holiday_petard_firework_expend),
            Gain = format:val_to_gain(RewardList, holiday_petard_firework_award),
            case role_gain:do_notice(Role, Loss ++ Gain) of
                {ok, NRole} ->
                    case SendRedCount < DayMaxRedNum of
                        true ->
                            RedLimitNum = DayMaxRedNum - SendRedCount,
                            case holiday_petard_mgr:call({add_score_and_get_id, ?petard_firework, Num, RedLimitNum}) of      %% 可以发红包
                                {NewScore, {RedId1, RedId2}} when is_integer(NewScore) andalso is_integer(RedId1) andalso is_integer(RedId2) ->
                                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("花火大会使用烟花"), util:fbin(?LS("烟花id:~w, 数量:~w"), [?petard_firework, Num])),
    
                                    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
                                    MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
                                    NewPetardReward = ref_petard_reward(NewScore, PetardReward),
                                    NewSendCount = SendRedCount + min(Num, RedLimitNum),
                                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{must_not_big = NewMustNotBig, petard_reward = NewPetardReward, send_red_count = NewSendCount},
                                    NewRole = NRole#role{m_holiday_petard = NewMHolidayPetard},
                                    sys_conn:pack_send(27000, {EndTime, NewScore, MaxScore, NewPetardReward}),     %% 推送基础信息
                                    holiday:push_bid_can_reward(NewRole, ?hd_93037_func_petard),
                                    role_group:apply(world, {?MODULE, push_fire, [Rid]}),     %% 全服推送烟花特效
                                    
                                    PetardRedPacketList = init_red_packet(NRole, EndTime, [], {RedId1, RedId2}),     %% 初始化红包
                                    d_ets_lib:save_d_ets(petard_red_packet, PetardRedPacketList),
                                    role_group:apply(world, {?MODULE, push_red_packet, []}),     %% 全服推送红包可领情况
                                    
                                    Msg = case NewSendCount >= DayMaxRedNum of
                                              true ->
                                                  ?T("已发放全服红包！今日发送红包次数已达上限");
                                              _ ->
                                                  ?T("已发放全服红包！")
                                          end,
                                    NewRole1 = role_trigger:fire([#evt_petard_firework{count = Num}], NewRole),
                                    NewRole2 = role_trigger:fire([#evt_petard_score{count = Num * holiday_petard_data:get_const(firework_score)}], NewRole1),
                                    NewRole3 = role_trigger:fire([#evt_petard_send_red_packet{count = min(Num, RedLimitNum)}], NewRole2),
                                    NewRole4 = role_trigger:fire([#evt_use_petard{count = Num}], NewRole3),
                                    {ok, NewRole4, ?false, Msg};
                                _ ->
                                    {false, ?T("物品使用失败！")}
                            end;
                        _ ->
                            case holiday_petard_mgr:call({add_score, ?petard_firework, Num}) of
                                NewScore when is_integer(NewScore) ->
                                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("花火大会使用烟花"), util:fbin(?LS("烟花id:~w, 数量:~w"), [?petard_firework, Num])),
    
                                    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
                                    MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
                                    NewPetardReward = ref_petard_reward(NewScore, PetardReward),
                                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{must_not_big = NewMustNotBig, petard_reward = NewPetardReward},
                                    NewRole = NRole#role{m_holiday_petard = NewMHolidayPetard},
                                    sys_conn:pack_send(27000, {EndTime, NewScore, MaxScore, NewPetardReward}),     %% 推送基础信息
                                    holiday:push_bid_can_reward(NewRole, ?hd_93037_func_petard),
                                    role_group:apply(world, {?MODULE, push_fire, [Rid]}),     %% 全服推送烟花特效
                                    NewRole1 = role_trigger:fire([#evt_petard_firework{count = Num}], NewRole),
                                    NewRole2 = role_trigger:fire([#evt_petard_score{count = Num * holiday_petard_data:get_const(firework_score)}], NewRole1),
                                    {ok, NewRole2, ?false, ?T("今日不能再发红包了！")};
                                _ ->
                                    {false, ?T("物品使用失败！")}
                            end
                    end;
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法使用礼花炮")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end;
use_petard(_Role, _Id, _Num) ->
    {false, ?T("无法使用该物品")}.

%% 初始化红包
init_red_packet(_Role, _EndTime, List, {RedId1, RedId2}) when RedId1 > RedId2 ->
    List;
init_red_packet(Role = #role{id = Rid, name = Name, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId}}, EndTime, List, {RedId1, RedId2}) ->
    Now = date:unixtime(),
    BlessRandList = holiday_petard_data:bless_msg(),
    {MsgId, _, _} = util:rand_list(BlessRandList, 2),
    PEndTime = min(EndTime, Now + ?hour_s(holiday_petard_data:get_const(effect_time))),
    PetardRedPacket = #petard_red_packet{id = RedId1, rid = Rid, name = Name, face_id = FaceId, avatar_bid = AvatarBaseId, num = 0,
        max_num = holiday_petard_data:get_const(max_get_num), is_max = ?false, mems = [], must_not = [], start_time = Now,
        end_time = PEndTime, msg_id = MsgId},
    init_red_packet(Role, EndTime, [PetardRedPacket | List], {RedId1 + 1, RedId2}).

%% @doc 领取积分进度奖励
-spec get_petard_score_award(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
get_petard_score_award(Role = #role{m_holiday_petard = MHolidayPetard = #m_holiday_petard{petard_reward = PetardReward, end_time = EndTime}}, Id) ->
    
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
            case lists:keyfind(Id, 1, PetardReward) of
                {Id, ?holiday_petard_reward_act} ->
                    Award = holiday_petard_data:get_score_award(Id),
                    Gain = format:val_to_gain(Award, holiday_petard_score_award),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole} ->
                            log:log_gain(Gain, Role, NRole, ?LS("花火大会积分奖励"), util:fbin(?LS("奖励id:~w, 获取:~w"), [Id, Award])),
                            NewPetardReward = lists:keystore(Id, 1, PetardReward, {Id, ?holiday_petard_reward_take}),
                            NewMHolidayPetard = MHolidayPetard#m_holiday_petard{petard_reward = NewPetardReward},
                            NewRole = NRole#role{m_holiday_petard = NewMHolidayPetard},
                            TotalScore = sys_env:get(total_petard_score, 0),
                            BaseMaxScore = holiday_petard_data:get_const(base_max_score),
                            MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
                            holiday:push_bid_can_reward(NewRole, ?hd_93037_func_petard),
                            sys_conn:pack_send(27000, {EndTime, TotalScore, MaxScore, NewPetardReward}),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("无法领取该奖励")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 领取/查看红包
-spec get_red_packet(#role{}, pos_integer()) -> {ok, #role{}, binary(), pos_integer(), term(), pos_integer(), pos_integer(), pos_integer()} | {false, binary()}.
get_red_packet(Role = #role{id = Rid, name = Name, lev = Lev, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBaseId},
    m_holiday_petard = MHolidayPetard = #m_holiday_petard{get_red_count = GetRedCount, red_packet_info = RedPacketInfo, get_red_info = GetRedInfo}},Id ) ->
    
    case holiday_lib:get_open_holiday(Role, [?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{} ->
            LimitNum = holiday_petard_data:get_const(max_day_get_num),
            case lists:keyfind(Id, 1, RedPacketInfo) of
                {Id, ?holiday_red_packet_act} when GetRedCount < LimitNum ->
                    case holiday_petard_mgr:call({get_red_packet, Rid, Name, Lev, FaceId, AvatarBaseId, Id}) of
                        {true, Msg, Id, Mems, Num, MaxNum, EndTime, RewardList, SendName, SendFaceId, SendAvatarBid} when RewardList =/= [] ->
                            Gain = format:val_to_gain(RewardList, holiday_petard_red_packet),
                            case role_gain:do_notice(Role, Gain) of
                                {ok, NRole} ->
                                    log:log_gain(Gain, Role, NRole, ?LS("花火大会打开红包"), util:fbin(?LS("红包id:~w, 获取:~w"), [Id, RewardList])),
                                    NewRedPacketInfo = lists:keystore(Id, 1, RedPacketInfo, {Id, ?holiday_red_packet_take}),
                                    NewMHolidayPetard = MHolidayPetard#m_holiday_petard{get_red_count = GetRedCount + 1, red_packet_info = NewRedPacketInfo, get_red_info = [Id | GetRedInfo]},
                                    NewRole = NRole#role{m_holiday_petard = NewMHolidayPetard},
                                    TranNewRedPacketInfo = covert_info(NewRedPacketInfo),
                                    sys_conn:pack_send(27002, {TranNewRedPacketInfo, GetRedCount + 1, LimitNum}),
                                    push_red_packet(NewRole),
                                    NewRole1 = role_trigger:fire([#evt_petard_red_packet{}], NewRole),
                                    {ok, NewRole1, Msg, Id, Mems, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("领取失败")}
                    end;
                {Id, ?holiday_red_packet_act} ->
                    {false, ?T("已超过今日领取上限")};
                {Id, ?holiday_red_packet_take} ->
                    case ets:lookup(petard_red_packet, Id) of
                        [#petard_red_packet{name = SendName, face_id = SendFaceId, avatar_bid = SendAvatarBid, num = Num, max_num = MaxNum, end_time = EndTime, mems = Mems} | _] ->
                            push_red_packet(Role),
                            {ok, Role, ?T("该红包已领取"), Id, Mems, Num, MaxNum, EndTime, SendName, SendFaceId, SendAvatarBid};
                        _ ->
                            {false, ?T("红包不存在")}
                    end;
                _ ->
                    {false, ?T("无法领取该红包")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% 刷新积分奖励列表
ref_petard_reward(NewScore, PetardReward) ->
    List = lists:keysort(2, holiday_petard_data:score_award_list()),
    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
    MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
    NewPetardReward = do_ref_petard_reward(List, NewScore, PetardReward, MaxScore),
    NewPetardReward.

do_ref_petard_reward([], _NewScore, PetardReward, _MaxScore) ->
    PetardReward;
do_ref_petard_reward([{Id, Pro} | Rest], NewScore, PetardReward, MaxScore) ->
    Flag = lists:keyfind(Id, 1, PetardReward),
    case NewScore >= MaxScore*(Pro/1000) andalso Flag =:= false of
        true ->
            do_ref_petard_reward(Rest, NewScore, [{Id, ?holiday_petard_reward_act} | PetardReward], MaxScore);
        _ ->
            do_ref_petard_reward(Rest, NewScore, PetardReward, MaxScore)
    end.

%% 抽取奖励
get_petard_award(_Type, MustNot, 0, RewardList) ->
    {MustNot, RewardList};
get_petard_award(Type, MustNot, Num, RewardList) ->
    Type1 = ?petard_meteor,
    Type2 = ?petard_firework,
    RandList = case Type of
                   Type1 ->
                       holiday_petard_data:meteor_award();
                   Type2 ->
                       holiday_petard_data:firework_award();
                   _ ->
                       holiday_petard_data:red_packet_award()
               end,
    Fun = fun({Id, Award, Pro, MustNotCount}, Acc) ->
        Count = list_util:keyfind(Id, MustNot, -1),
        case Count < MustNotCount of
            true ->
                [{Id, Award, Pro} | Acc];
            _ ->
                Acc
        end
          end,
    RandList1 = lists:foldl(Fun, [], RandList),
    {Id, Award, _Pro} = util:rand_list(RandList1, 3),
    NewMustNot = do_must_not(Type, Id, MustNot),   %% 处理抽中N次后必不出的数据
    NewRewardList = item_lib:merge(RewardList, Award),
    get_petard_award(Type, NewMustNot, Num - 1, NewRewardList).

do_must_not(Type, Id, MustNot) ->
    Type1 = ?petard_meteor,
    Type2 = ?petard_firework,
    MustNotCount = case Type of
                       Type1 ->
                           holiday_petard_data:meteor_must_not(Id);
                       Type2 ->
                           holiday_petard_data:firework_must_not(Id);
                       _ ->
                           holiday_petard_data:red_packet_must_not(Id)
                   end,
    case MustNotCount > 0 of
        true ->
            Count = list_util:keyfind(Id, MustNot, 0),
            NewMustNot = lists:keystore(Id, 1, MustNot, {Id, Count + 1}),
            NewMustNot;
        _ ->
            MustNot
    end.