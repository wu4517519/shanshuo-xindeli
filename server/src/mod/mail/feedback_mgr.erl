%%----------------------------------------------------
%% 反馈处理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(feedback_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_log/1
    ,get_log_info/2
]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("mail.hrl").

%% @doc 获取角色反馈记录
get_log(#role{id = Id}) -> get_log(Id);
get_log(Id) ->
    case ets:lookup(feedback_log, Id) of
        L = [_ | _] -> L;
        _ ->
            case dets:lookup(feedback_log, Id) of
                L = [_ | _] ->
                    Now = date:unixtime(),
                    L2 = [check_time_out(Now, Info) || Info <- L],
                    [update_feedback(Info2) || Info2 <- L2],
                    L;
                _ -> []
            end
    end.

%% @doc 获取角色反馈详情
get_log_info(RoleId, Id) ->
    FeedLisst = get_log(RoleId),
    case lists:keyfind(Id, #role_feedback_info.id, FeedLisst) of
        Info = #role_feedback_info{} -> Info;
        _ -> undefined
    end.

%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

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
    d_ets_lib:new_d_ets(feedback_log, "dets/feedback_log.dets", #role_feedback_info.role_id, duplicate_bag),
    d_ets_lib:new_d_ets(feedback_do_submit, "dets/feedback_do_submit.dets", 1, set),
    dets:to_ets(feedback_do_submit, feedback_do_submit),
    util:set_ms_timer(do_submit, util:rand(30000, 60000), do_submit),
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
%% 反馈读取
do_handle_info({read_feedback, RoleId, FeedbackId}, State) ->
    case feedback_mgr:get_log_info(RoleId, FeedbackId) of
        Info = #role_feedback_info{status2 = 0} ->
            NewInfo = Info#role_feedback_info{status2 = 1},
            update_feedback(NewInfo);
        _ ->
            skip
    end,
    {noreply, State};
%% 新增反馈
do_handle_info({new_feedback, RoleFeedInfo = #role_feedback_info{role_id = RoleId, id = FeedbackId}}, State) ->
    calc_del_feedback_log(RoleId),
    ets:insert(feedback_log, RoleFeedInfo),
    dets:insert(feedback_log, RoleFeedInfo),
    role_lib:cast(by_id, RoleId, {feedback, update_feed, [FeedbackId]}),
    {noreply, State};
%% 新增追问
do_handle_info({new_questions, RoleId, FeedbackId, Content}, State) ->
    case feedback_mgr:get_log_info(RoleId, FeedbackId) of
        Info = #role_feedback_info{questions_lists = QList} ->
            Now = date:unixtime(),
            NewQList = [{Now, Content} | QList],
            NewInfo = Info#role_feedback_info{end_msg_time = Now, questions_lists = NewQList, state = ?feedback_state_1},
            update_feedback(NewInfo),
            role_lib:cast(by_id, RoleId, {feedback, update_feed, [FeedbackId]});
        _Err ->
            ?ERR("新增追问时找不到该反馈信息:~w", [{RoleId, FeedbackId, _Err}]),
            skip
    end,
    {noreply, State};
%% 新增回复
do_handle_info({new_answer, RoleId, FeedbackId, AnswerInfo}, State) ->
    ?INFO("收到客服反馈回复~w", [{RoleId, FeedbackId}]),
    case feedback_mgr:get_log_info(RoleId, FeedbackId) of
        Info = #role_feedback_info{answer_lists = AnswerLists} ->
            Now = date:unixtime(),
            NewQList = [{Now, AnswerInfo} | AnswerLists],
            NewInfo = Info#role_feedback_info{state = ?feedback_state_2, status2 = 0, end_msg_time = Now, answer_lists = NewQList},
            update_feedback(NewInfo),
            role_lib:cast(by_id, RoleId, {feedback, update_feed, [FeedbackId]});
        _Err ->
            ?ERR("新增追问时找不到该反馈信息:~w", [{RoleId, FeedbackId, _Err}]),
            skip
    end,
    {noreply, State};
%% 玩家确认已解决问题
do_handle_info({do_finish, RoleId, Id}, State) ->
    case feedback_mgr:get_log_info(RoleId, Id) of
        Info = #role_feedback_info{state = StateT} when StateT =/= ?feedback_state_3 andalso StateT =/= ?feedback_state_4 ->
            ?INFO("玩家确认已解决问题:~w", [{RoleId, Id}]),
            Now = date:unixtime(),
            NewInfo = Info#role_feedback_info{state = ?feedback_state_3, finish_time = Now},
            ets:insert(feedback_do_submit, {{RoleId, Id}, Now, ?feedback_state_3}),
            dets:insert(feedback_do_submit, {{RoleId, Id}, Now, ?feedback_state_3}),
            update_feedback(NewInfo),
            role_lib:cast(by_id, RoleId, {feedback, update_feed, [Id]});
        _Err ->
            ?ERR("玩家确认已解决问题时找不到该反馈信息:~w", [{RoleId, Id, _Err}]),
            skip
    end,
    {noreply, State};
%% 玩家评分
do_handle_info({do_score, RoleId, Id, Score}, State) ->
    case feedback_mgr:get_log_info(RoleId, Id) of
        Info = #role_feedback_info{state = StateT} when StateT == ?feedback_state_3 ->
            Now = date:unixtime(),
            NewInfo = Info#role_feedback_info{state = ?feedback_state_4, score = Score, score_time = Now},
            ets:insert(feedback_do_submit, {{RoleId, Id}, Now, ?feedback_state_4}),
            dets:insert(feedback_do_submit, {{RoleId, Id}, Now, ?feedback_state_4}),
            update_feedback(NewInfo),
            role_lib:cast(by_id, RoleId, {feedback, update_feed, [Id]});
        _Err ->
            ?ERR("玩家玩家评分时找不到该反馈信息:~w", [{RoleId, Id, _Err}]),
            skip
    end,
    {noreply, State};
%% 循环上报处理
do_handle_info(do_submit, State) ->
%%    ?DEBUG("尝试上报状态变更"),
    do_submit(),
    util:set_ms_timer(do_submit, util:rand(30000, 60000), do_submit),
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

% 上报一次反馈状态变更
do_submit() ->
    case ets:first(feedback_do_submit) of
        Key = {{Rid, Sid}, Id} ->
            case ets:lookup(feedback_do_submit, Key) of
                [{_, Time, Status} | _] ->
                    case feedback_mgr:get_log_info({Rid, Sid}, Id) of
                        #role_feedback_info{state = StateT} when StateT == Status ->
                            SubStatus = get_http_status(StateT),
                            Url = lists:concat(["http://", game_lib:oss_url(),"/index.php/message/feedbackStatus"]),
                            Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
                            Extend = lists:flatten(json:encode({struct,[{order_id, util:fbin("~w_~s:~w", [Rid, Sid, Id])}, {status, SubStatus}]})),
                            List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign}, {extend, Extend}],
                            Body = game_lib:to_url_body_str(List),
                            ?DEBUG("反馈请求本体 ~w", [Body]),
                            case catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []) of
                                {ok, {_StatusLine, _Headers, RtnBody}} ->
                                    case ejson:decode(RtnBody) of
                                        {[{<<"success">>, true} | _]} ->
                                            ?INFO("客服反馈状态更新更新成功~w", [{Key, Time, Status}]),
                                            ets:delete(feedback_do_submit, Key),
                                            dets:delete(feedback_do_submit, Key),
                                            ok;
                                        {[{<<"success">>, false},{<<"message">>, Msg}]} when is_binary(Msg) ->
                                            ?ERR("客服反馈状态更新接口提交异常~w", [Msg]),
                                            {false, Msg};
                                        _ ->
                                            ?ERR("ret==>~ts", [RtnBody]),
                                            {false, ?T("提交失败")}
                                    end;
                                {error, _Reason} ->
                                    ?ERR("客服反馈状态更新接口提交异常~w", [_Reason]),
                                    {false, ?T("提交失败")};
                                Any ->
                                    ?ERR("客服反馈状态更新接口提交异常~w", [Any]),
                                    {false, ?T("提交失败")}
                            end;
                        _ ->
                            ?INFO("客服反馈状态更新更新时与当前订单状态不一致，不予上报~w", [{Key, Time, Status}]),
                            ets:delete(feedback_do_submit, Key),
                            dets:delete(feedback_do_submit, Key),
                            {false, ?T("提交失败")}
                    end;
                _ ->
                    ?INFO("客服反馈状态更新更新时找不到数据~w", [Key]),
                    ets:delete(feedback_do_submit, Key),
                    dets:delete(feedback_do_submit, Key),
                    ok
            end;
        _ ->
            ok
    end.
get_http_status(?feedback_state_3) -> 3;
get_http_status(?feedback_state_4) -> 5;
get_http_status(?feedback_state_5) -> 4;
get_http_status(_Any) ->
    ?ERR("反馈状态更新异常数据:~w", [_Any]),
    0.

%% @doc 过期检查
check_time_out(Now, Info = #role_feedback_info{end_msg_time = EndMsgTime, state = ?feedback_state_2}) ->
    case Now >= (EndMsgTime + ?day_s(7)) of
        true ->
            Info#role_feedback_info{state = ?feedback_state_5};
        _ ->
            Info
    end;
check_time_out(Now, Info = #role_feedback_info{end_msg_time = EndMsgTime, state = ?feedback_state_3}) ->
    case Now >= (EndMsgTime + ?day_s(3)) of
        true ->
            Info#role_feedback_info{state = ?feedback_state_5};
        _ ->
            Info
    end;
check_time_out(_Now, Info) -> Info.


%% @doc 更新反馈数据信息
-spec update_feedback(#role_feedback_info{}) -> ok.
update_feedback(Info = #role_feedback_info{role_id = MyId, id = Fid}) ->
    del_feedback(MyId, Fid),
    ets:insert(feedback_log, Info),
    dets:insert(feedback_log, Info).

%% @doc 删除好友信息 单方
-spec del_feedback(Rid::role_id(), Fid::role_id()) -> ok.
del_feedback(Rid, Fid) ->
    ets:match_delete(feedback_log, #role_feedback_info{role_id = Rid, id = Fid, _ = '_'}),
    dets:match_delete(feedback_log, #role_feedback_info{role_id = Rid, id = Fid, _ = '_'}).

%% @doc 计算出该删除的反馈
calc_del_feedback_log(RoleId) ->
    L = get_log(RoleId),
    case length(L) > 10 of
        true ->
            [DelId | _] = lists:keysort(#role_feedback_info.id, L),
            del_feedback(RoleId, DelId);
        _ ->
            ok
    end.