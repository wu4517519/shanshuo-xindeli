%%----------------------------------------------------
%  新版回归活动管理进程
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_return_new_mgr).
-behaviour(gen_server).
-record(state, {}).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_petard.hrl").
-include("log.hrl").
-include("mail.hrl").
-include("holiday.hrl").
-include("condition.hrl").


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
    d_ets_lib:new_d_ets(holiday_return_new_red_packet, "dets/holiday_return_new_red_packet.dets", #petard_red_packet.id, set),
    d_ets_lib:load_dets_to_ets(holiday_return_new_red_packet, undefined),

    %% 获得兑换道具数量
    d_ets_lib:new_d_ets(holiday_return_new_exchage_item, "dets/holiday_return_new_exchage_item.dets", 1, set),
    d_ets_lib:load_dets_to_ets(holiday_return_new_exchage_item, undefined),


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
    d_ets_lib:save(holiday_return_new_red_packet),
    d_ets_lib:save(holiday_return_new_exchage_item),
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
do_handle_call({get_id, Num}, _From, State) ->
    OldId1 = sys_env:get(return_red_packet_id, 1),
    OldId2 = OldId1 + Num -1,
    sys_env:save(return_red_packet_id, OldId1 + Num),
    {reply, {OldId1, OldId2}, State};
do_handle_call({get_red_packet, Period, Rid, Name, Lev, FaceId, AvatarBaseId, Id}, _From, State) ->
    Now  = date:unixtime(),
    Reply =
    case ets:lookup(holiday_return_new_red_packet, Id) of
        [RedPacket = #petard_red_packet{name = SendName, face_id = SendFaceId, avatar_bid = SendAvatarBid, num = Num, max_num = MaxNum, end_time = EndTime, must_not = MustNot, mems = Mems} | _] ->
            case Num < MaxNum of
                true ->
                    case Now < EndTime of
                        true ->
                            {NewMustNot, RewardList} = holiday_return_new_red_packet:get_petard_award(Period, 1, MustNot, 1, []),
                            GetRedPacketInfo = #get_red_packet_info{r_id = Rid, red_id = Id, name = Name, lev = Lev, face_id = FaceId, avatar_bid = AvatarBaseId, time = Now, item = RewardList},
                            Flag = util:if_true((Num + 1) >= MaxNum, ?true, ?false),
                            NewRedPacket = RedPacket#petard_red_packet{num = Num + 1, is_max = Flag, must_not = NewMustNot, mems = [GetRedPacketInfo | Mems]},
                            d_ets_lib:save_ets(holiday_return_new_red_packet, NewRedPacket),
                            %% 保存红包传闻
                            BroadCastList = sys_env:get(return_red_packet_broadcast, []),
                            NewBroadCastList = lists:sublist([GetRedPacketInfo | BroadCastList], holiday_return_new_data:get_const(broadcast_num)),
                            sys_env:save(return_red_packet_broadcast, NewBroadCastList),
            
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
do_handle_info(_Info, State) ->
    {noreply, State}.
