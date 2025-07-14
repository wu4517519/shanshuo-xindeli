%%----------------------------------------------------
%  花火大会管理进程
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_petard_mgr).
-behaviour(gen_server).
-record(state, {}).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    check/0
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_petard.hrl").
-include("log.hrl").
-include("mail.hrl").
-include("holiday.hrl").
-include("condition.hrl").

%% @doc 获取活动时间
check() ->
    CampId = sys_env:get(holiday_petard_campid, 0),
    case holiday_lib:get_open_holiday([?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{camp_id = CampId, condition = Cond} ->
            case check_cond(Cond) of
                true ->
                    ?MODULE ! {send_mail},  %% 定时邮件
                    Now = date:unixtime(),
                    SelfAddInfoList = sys_env:get(self_add_info, []),
                    set_day_self_add(SelfAddInfoList, Now),     %% 设置天自增定时检查
                    ?MODULE ! {every_self_add_check_timer};     %% 设置定时自增
                _ ->
                    skip
            end;
        #holiday{camp_id = NewCampId, start_time = StartTime, end_time = EndTime, condition = Cond}  ->
            case check_cond(Cond) of
                true ->
                    sys_env:save(holiday_petard_campid, NewCampId),
                    sys_env:save(holiday_petard_arg, {StartTime, EndTime, Cond}),    %% 保存活动数据
                    %% 清空上期数据
                    sys_env:save(self_add_info, []),
                    sys_env:save(total_petard_score, 0),
                    sys_env:save(red_packet_broadcast, []),
                    sys_env:save(red_packet_id, 1),
                    sys_env:save(every_gold_score, 0),
                    sys_env:save(every_gold_time, 0),
                    d_ets_lib:clear_d_ets(petard_red_packet),

                    util:set_ms_timer(get_alive_num, util:rand(2000, 8000), {get_alive_num_timer}),    %% 获取开启前一天的活跃人数，计算本服的实际最大热度
                    ?MODULE ! {send_mail},  %% 定时邮件
                    ?MODULE ! {calc_self_add};   %% 处理自增条件
                _ ->
                    skip
            end;

        _ ->
            sys_env:save(holiday_petard_campid, 0),
            sys_env:save(holiday_petard_arg, {0, 0, 0}),    %% 保存活动数据
            %% 清空上期数据
            sys_env:save(self_add_info, []),
            sys_env:save(total_petard_score, 0),
            sys_env:save(red_packet_broadcast, []),
            sys_env:save(red_packet_id, 1),
            sys_env:save(every_gold_score, 0),
            sys_env:save(every_gold_time, 0),
            d_ets_lib:clear_d_ets(petard_red_packet)
    
    end.

check_cond([]) ->
    true;
check_cond([#condition{label = open_srv_time, op = Op, val = Val} | Rest]) ->
    Time = sys_env:get(open_timestamp),
    case comp(Op, Time, Val) of
        true ->
            check_cond(Rest);
        _ ->
            false
    end;
check_cond([#condition{label = open_srv_day, op = Op, val = Val} | Rest]) ->
    Time = date:open_srv_day(),
    case comp(Op, Time, Val) of
        true ->
            check_cond(Rest);
        _ ->
            false
    end;
check_cond([_ | Rest]) ->
    check_cond(Rest).

%% 执行比较
comp(ue, Val, TargetVal) -> Val =/= TargetVal;
comp(eq, Val, TargetVal) -> Val =:= TargetVal;
comp(lt, Val, TargetVal) -> Val < TargetVal;
comp(gt, Val, TargetVal) -> Val > TargetVal;
comp(le, Val, TargetVal) -> Val =< TargetVal;
comp(ge, Val, TargetVal) -> Val >= TargetVal;
comp(include, L, TargetVal) -> lists:member(TargetVal, L);
comp(not_in, L, TargetVal) -> lists:member(TargetVal, L) =:= false.


%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),

    %% 红包数据
    d_ets_lib:new_d_ets(petard_red_packet, "dets/petard_red_packet.dets", #petard_red_packet.id, set),
    d_ets_lib:load_dets_to_ets(petard_red_packet, undefined),
    
    
    State = #state{},
    
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;
do_handle_call({add_score, Type, Num}, _From, State) ->
    Score = get_score(Type),
    OldScore = sys_env:get(total_petard_score, 0),
    NewScore = OldScore + Score * Num,
    role_group:apply(world, {holiday_petard, apply_ref_petard_reward, []}),     %% 全服推送刷新积分和红点
    sys_env:save(total_petard_score, NewScore),
    {reply, NewScore, State};
do_handle_call({add_score_and_get_id, Type, Num, RedLimitNum}, _From, State) ->
    Score = get_score(Type),
    OldScore = sys_env:get(total_petard_score, 0),
    NewScore = OldScore + Score * Num,
    sys_env:save(total_petard_score, NewScore),
    OldId1 = sys_env:get(red_packet_id, 1),
    OldId2 = OldId1 + min(Num, RedLimitNum) -1,
    sys_env:save(red_packet_id, OldId1 + Num),
    role_group:apply(world, {holiday_petard, apply_ref_petard_reward, []}),     %% 全服推送刷新积分和红点
    {reply, {NewScore, {OldId1, OldId2}}, State};
do_handle_call({get_red_packet, Rid, Name, Lev, FaceId, AvatarBaseId, Id}, _From, State) ->
    Now  = date:unixtime(),
    Reply =
    case ets:lookup(petard_red_packet, Id) of
        [RedPacket = #petard_red_packet{name = SendName, face_id = SendFaceId, avatar_bid = SendAvatarBid, num = Num, max_num = MaxNum, end_time = EndTime, must_not = MustNot, mems = Mems} | _] ->
            case Num < MaxNum of
                true ->
                    case Now < EndTime of
                        true ->
                            {NewMustNot, RewardList} = holiday_petard:get_petard_award(0, MustNot, 1, []),
                            GetRedPacketInfo = #get_red_packet_info{r_id = Rid, red_id = Id, name = Name, lev = Lev, face_id = FaceId, avatar_bid = AvatarBaseId, time = Now, item = RewardList},
                            Flag = util:if_true((Num + 1) >= MaxNum, ?true, ?false),
                            NewRedPacket = RedPacket#petard_red_packet{num = Num + 1, is_max = Flag, must_not = NewMustNot, mems = [GetRedPacketInfo | Mems]},
                            d_ets_lib:save_d_ets(petard_red_packet, NewRedPacket),
                            %% 保存红包传闻
                            BroadCastList = sys_env:get(red_packet_broadcast, []),
                            NewBroadCastList = lists:sublist([GetRedPacketInfo | BroadCastList], holiday_petard_data:get_const(broadcast_num)),
                            sys_env:save(red_packet_broadcast, NewBroadCastList),
            
                            {true, ?T("领取成功"), Id, [GetRedPacketInfo | Mems], Num + 1, MaxNum, EndTime, RewardList, SendName, SendFaceId, SendAvatarBid};
                        _ ->
                            {false, ?T("该红包已过期")}
                    end;
                _ ->
                    {false, ?T("红包已领取完毕！请重新选择！")}
            end;
        _ ->
            {false, ?T("无法领取该红包")}
    end,
    {reply, Reply, State};
do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
do_handle_info({get_alive_num_timer}, State) ->     %% 获取开启前一天的活跃人数，计算本服的实际最大热度
    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
    AliveNum = max(get_alive_num(), 1),
    Pro = get_pro(AliveNum)/1000,
    RealMaxScore = round(BaseMaxScore * Pro),
    RealMaxScore = sys_env:save(real_max_score, RealMaxScore),
    role_group:apply(world, {holiday_petard, apply_ref_petard_reward, []}),     %% 全服推送刷新基础信息
    {noreply, State};
do_handle_info({check}, State) ->     %% 活动重载时调用本进程方法
    check(),
    {noreply, State};
do_handle_info({send_mail}, State) ->   %% 活动最后一天邮件提醒
    Now = date:unixtime(),
    {_, EndTime, _} = sys_env:get(holiday_petard_arg, {0,0,0}),
    Time = EndTime - ?day_s - Now + util:rand(60,180),
    case Time > 0 of
        true ->
            util:set_timer(notice_timer, Time, {send_notice_mail});
        _ ->
            skip
    end,
    {noreply, State};
do_handle_info({send_notice_mail}, State) ->
    ?INFO("花火大会提醒使用"),
    case holiday_lib:get_open_holiday([?hd_3037_func_petard, ?hd_93037_func_petard, ?hd_993037_func_petard]) of
        #holiday{condition = Conds} ->
            EndTime = date:unixtime() + ?hour_s(24),
            mail:global_send(#gmail{id = holiday_petard_notice, end_time = EndTime, subject = ?T("花火大会活动提醒"), content = ?T("亲爱的冒险者大人，花火大会活动即将结束，您若有未使用的节日活动道具（含流星弹、礼花炮、花火积分），请及时使用与兑换，烟花道具及积分将在活动结束后回收处理"), conds = Conds});
        _ ->
            skip
    end,
    {noreply, State};
do_handle_info({calc_self_add}, State) ->    %% 处理自增条件
    Now = date:unixtime(),
    BaseMaxScore = holiday_petard_data:get_const(base_max_score),
    MaxScore = sys_env:get(real_max_score, BaseMaxScore),   %% 本服最大积分
    SelfAddList = holiday_petard_data:self_add_list(),
    SelfAddInfoList = [#self_add_info{id = Id, time = Now + ?day_s(Id-1) + 30, score = round((MaxScore * Pro) / 1000), status = 0, total_time = TotalTime, interval = Interval}|| {Id, Pro, Interval, TotalTime} <- SelfAddList],    %% 设置天自增参数
    NewSelfAddInfoList = lists:keysort(#self_add_info.id, SelfAddInfoList),
    sys_env:save(self_add_info, NewSelfAddInfoList),     %% 储存自增条件
    ?INFO("--------------处理了自增条件----------~w------------------\n",[NewSelfAddInfoList]),
    set_day_self_add(NewSelfAddInfoList, Now),
    {noreply, State};
do_handle_info({day_self_add_check_timer, SelfAddInfo = #self_add_info{id = Id, score = Score, interval = Interval, total_time = TotalTime}}, State) ->     %% 天自增检查
    Now = date:unixtime(),
    sys_env:save(day_self_add_info, SelfAddInfo),   %% 每天自增信息
    ?INFO("----------------------------每天自增信息----------~w------------------\n",[SelfAddInfo]),
    EveryGoldScore = sys_env:get(every_gold_score, 0),     %% 每次自增的目标值
    NewEveryGoldScore = EveryGoldScore + round(Score/(?hour_s(TotalTime)/Interval)),
    sys_env:save(every_gold_score, NewEveryGoldScore),
    
    sys_env:save(every_gold_time, Now + Interval - 1),
    util:set_timer(every_self_add_check_timer, Interval - 1, {every_self_add_check_timer}),   %% 设置定时自增
    OldSelfAddInfoList = sys_env:get(self_add_info),
    NewSelfAddInfoList = lists:keyreplace(Id, #self_add_info.id, OldSelfAddInfoList, SelfAddInfo#self_add_info{status = 1}),
    sys_env:save(self_add_info, NewSelfAddInfoList),
    ?INFO("----------------------------执行了天定时----------~w------------------\n",[NewSelfAddInfoList]),
    set_day_self_add(NewSelfAddInfoList, Now),
    {noreply, State};
do_handle_info({every_self_add_check_timer}, State) ->    %% 定时自增
    Now = date:unixtime(),
    Time = sys_env:get(every_gold_time, 0),
    case Now >= Time of
        true ->
            case sys_env:get(day_self_add_info, 0) of
                #self_add_info{score = Score, interval = Interval, total_time = TotalTime} ->
                    EveryGoldScore = sys_env:get(every_gold_score, 0),
                    PetardScore = sys_env:get(total_petard_score, 0),
                    case PetardScore < EveryGoldScore of
                        true ->
                            sys_env:save(total_petard_score, EveryGoldScore),
                            role_group:apply(world, {holiday_petard, apply_ref_petard_reward, []});     %% 全服推送自增后刷新积分和红点
                        _ ->
                            skip
                    end,
                    NewEveryGoldScore = EveryGoldScore + round(Score/(?hour_s(TotalTime)/Interval)),
                    sys_env:save(every_gold_score, NewEveryGoldScore),
                    ?INFO("--------------执行了定时自增----------~w------------------\n",[{EveryGoldScore, NewEveryGoldScore}]),
                    NewTime = Time + Interval - 1,
                    sys_env:save(every_gold_time, NewTime),
                    util:set_timer(every_self_add_check_timer, Interval - 1, {every_self_add_check_timer});   %% 设置定时自增
                _ ->
                    skip
            end;
        _ ->
            util:set_timer(every_self_add_check_timer, Time - Now, {every_self_add_check_timer})   %% 设置定时自增
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

%% 设置天自增检查
set_day_self_add(SelfAddInfoList, Now) ->
    case get_recent_time(SelfAddInfoList, Now) of
        SelfAdd = #self_add_info{time = Time} ->
            ?INFO("--------------设了天定时检查----------~w------------------\n",[SelfAdd]),
            util:set_timer(day_self_add_check_timer, max(0, Time - Now), {day_self_add_check_timer, SelfAdd});
        _ ->
            skip
    end.

%% 获取最近一次检查自增的时间
get_recent_time([], _Now) ->
    false;
get_recent_time([SelfAdd = #self_add_info{time = Time, status = Status} | Rest], Now) ->
    case Time > Now andalso Status =:= 0 of
        true ->
            SelfAdd;
        _ ->
            get_recent_time(Rest, Now)
    end.

get_score(Type) ->
    Type1 = ?petard_meteor,
    Type2 = ?petard_firework,
    Score = case Type of
                Type1 ->
                    holiday_petard_data:get_const(meteor_score);
                Type2 ->
                    holiday_petard_data:get_const(firework_score);
                _ ->
                    0
            end,
    Score.

%% @doc 获取过去一天本服的在线人数
get_alive_num() ->
    LimitDay = 1,
    LimitTime = date:unixtime() - ?day_s(LimitDay),
    case db:get_one("select count(*) from role where logout_time > ? or login_time > ?", [LimitTime, LimitTime], 60000) of
        {ok, Num} -> Num;
        _ -> 0
    end.

%% 获取本服系数
get_pro(AliveNum) ->
    ProList = lists:keysort(2, holiday_petard_data:score_pro_list()),
    do_get_pro(ProList, AliveNum).

do_get_pro([], _AliveNum) ->
    800;
do_get_pro([{_, Min, Max, Pro} | Rest], AliveNum) ->
    case AliveNum >= Min andalso AliveNum =< Max of
        true ->
            Pro;
        _ ->
            do_get_pro(Rest, AliveNum)
    end.
    