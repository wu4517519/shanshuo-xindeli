%%----------------------------------------------------
%% 合服问卷
%%
%% @author linguohui
%%----------------------------------------------------
-module(voting_mgr).
-behaviour(gen_server).
-export([
    update_voting/1
    ,get_voting/0
    ,vote/2
    ,push_result/0
    ,info_result/1
    ,push_status/1
    ,ready/1
    ,gm_delete/0
    ,tabtolist/0
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("voting.hrl").
-include("role.hrl").
-include("vip.hrl").
-include("mail.hrl").

tabtolist() ->
    ets:tab2list(voting).

%% @doc 查询结果
-spec info_result(pos_integer()) -> ok.
info_result(VoteId) ->
    P = sys_env:get(platform),
    Z = sys_env:get(zone_id),
    case get_voting() of
        #voting{start_time = StartTime, end_time = EndTime, voting_list = VotingList} ->
            case lists:keyfind(VoteId, #voting_detail.id, VotingList) of
                #voting_detail{role_voting = RoleVotingList} ->
                    %%投票期间活跃人数
                    LiveNum = get_alive_num(StartTime, EndTime),
                    {AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints} = vote_result(RoleVotingList, 0, 0, 0, 0),
                    AllNum = AgreeNum + DisAgreeNum,
                    M1 = AllNum / max(1, LiveNum),
                    M2 = AgreeNum / max(1, AllNum),
                    M3 = DisAgreeNum / max(1, AllNum),
                    M4 = (AgreePoints - DisAgreePoints) / max(1, (AgreePoints + DisAgreePoints)),
                    ?P("平台:~ts   区号:~w  ~n支持点数:~w,   反对点数:~w,    总点数:~w~n本服支持总人数:~w,    本服反对总人数:~w,        本服投票总人数:~w~n本服投票参与率:~w,  支持人数率:~w,  反对人数率:~w,   投票支持比:~w ", [P, Z, AgreePoints, DisAgreePoints, AgreePoints + DisAgreePoints, AgreeNum, DisAgreeNum, AgreeNum + DisAgreeNum, M1, M2, M3, M4]);
                _ ->
                    ?P("平台:~ts   区号:~w 无投票信息", [P, Z])
            end;
        _ ->
            ?P("平台:~ts   区号:~w 无投票信息", [P, Z])
    end.

%% gm清除数据
gm_delete() ->
    ets:delete_all_objects(voting),
    dets:delete_all_objects(voting).

%% @doc 客户端加载好了推送投票状态
-spec ready(#role{}) -> ok.
ready(Role) ->
    {ok, Status, IsVote, Flag, LastTime}  = push_status(Role),
    sys_conn:pack_send(10991, {Status, IsVote, Flag, LastTime}),
    ok.

%% @doc 推送投票状态内容
push_status(#role{id = Id}) ->
    Now = date:unixtime(),
    case get_voting() of
        %%投票期间
        #voting{id = VotingId, start_time = StartTime, end_time = EndTime, voting_list = VotingList} when VotingId > 0, Now >= StartTime, Now =< EndTime ->
            LastTime = max(0, EndTime - Now),
            case lists:keyfind(VotingId, #voting_detail.id, VotingList) of
                #voting_detail{role_voting = RoleVoting} ->
                    case lists:keyfind(Id, 1, RoleVoting) of
                        {Id, _, Flag} ->
                            {ok, ?VOTING_VOTE, ?true, Flag, LastTime};
                        _ ->
                            {ok, ?VOTING_VOTE, ?false, ?false, LastTime}
                    end;
                _ ->
                    {ok, ?VOTING_VOTE, ?false, ?false, LastTime}
            end;
        %%公告期间
        #voting{id = VotingId, end_time = EndTime, board_time = BoardTime, voting_list = VotingList} when VotingId > 0, Now >= EndTime, Now =< BoardTime ->
            LastTime = max(0, BoardTime - Now),
            case lists:keyfind(VotingId, #voting_detail.id, VotingList) of
                #voting_detail{role_voting = RoleVoting} ->
                    case lists:keyfind(Id, 1, RoleVoting) of
                        {Id, _, Flag} ->
                            {ok, ?VOTING_BOARD, ?true, Flag, LastTime};
                        _ ->
                            {ok, ?VOTING_BOARD, ?false, ?false, LastTime}
                    end;
                _ ->
                    {ok, ?VOTING_BOARD, ?false, ?false, LastTime}
            end;
        %%无投票
        _ ->
            {ok, ?VOTING_NO, ?false, ?false, 0}
    end.


%% @doc 投票结果
-spec push_result() -> {ok, pos_integer(), pos_integer()} | {false, string()}.
push_result() ->
    Now = date:unixtime(),
    case get_voting() of
        #voting{end_time = EndTime, board_time = BoardTime, id = Id, voting_list = VotingList} when Now >= EndTime, Now =< BoardTime ->
            case lists:keyfind(Id, #voting_detail.id, VotingList) of
                #voting_detail{role_voting = RoleVotingList} ->
                    {_, _, AgreePoints, DisAgreePoints} = vote_result(RoleVotingList, 0, 0, 0, 0),
                    {ok, AgreePoints, DisAgreePoints, Id};
                _ ->
                    {false, ?T("目前不可以查看投票结果")}
            end;
        _ ->
            {false, ?T("目前不可以查看投票结果")}
    end.

%% @doc 投票
-spec vote(#role{}, pos_integer()) -> ok | {false, string()}.
vote(#role{id = RoleId, m_vip = #m_vip{lev = VipLev}, reg_time = RegTime, lev = Lev}, Flag) ->
    case check_vote_cond(RoleId, RegTime, Lev) of
        ok ->
            info({vote, RoleId, VipLev, Flag}),
            ok;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 更新投票数据
-spec update_voting(#voting{}) -> ok.
update_voting(Data)->
    ets:insert(voting, Data),
    dets:insert(voting, Data).


%% @doc 获取投票信息
-spec get_voting() -> #voting{} | false.
get_voting() ->
    case catch ets:tab2list(voting) of
        [V = #voting{}] ->
            V;
        _ ->
            false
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
    dets:open_file(voting, [{file, "./dets/voting.dets"}, {keypos, #voting.platform_zone}]),
    ets:new(voting, [set, named_table, public, {keypos, #voting.platform_zone}]),
    load_data(),
    load_voting(),
    Ref = erlang:send_after(60 * 1000, self(), detection),
    put(detection, Ref),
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
%%投票结束 发送邮件和做公告定时器
do_handle_info(voting_timeout, State) ->
    case get(voting_timeout) of
        OldRef when is_reference(OldRef) -> erlang:cancel_timer(OldRef);
        _ -> skip
    end,

    Now = date:unixtime(),
    case get_voting() of
        Voting = #voting{board_time = BoardTime} ->
            send_email(Voting),
            Ref = erlang:send_after((max(0, BoardTime - Now)) * 1000, self(), board_timeout),
            put(board_timeout, Ref),
            role_group:apply(world, {?MODULE, ready, []});
        _ ->
            skip
    end,
    {noreply, State};
%%公告结束 清除数据
do_handle_info(board_timeout, State) ->
    case get(board_timeout) of
        OldRef when is_reference(OldRef) -> erlang:cancel_timer(OldRef);
        _ -> skip
    end,
    case get_voting() of
        Voting = #voting{id = Id, finish_id = IdList} ->
            NewVoting = Voting#voting{id = 0, start_time = 0, end_time = 0, board_time = 0, is_email = ?false, finish_id = [Id | IdList]},
            update_voting(NewVoting),
            role_group:apply(world, {?MODULE, ready, []});
        _ ->
            skip
    end,
    {noreply, State};
%每分钟检测是否有投票
do_handle_info(detection, State) ->
    case get(detection) of
        OldRef when is_reference(OldRef) -> erlang:cancel_timer(OldRef);
        _ -> skip
    end,
    detection(),
    Ref = erlang:send_after(60 * 1000, self(), detection),
    put(detection, Ref),
    {noreply, State};
%投票
do_handle_info({vote, RoleId, VipLev, Flag}, State) ->
    case get_voting() of
        Voting = #voting{id = Id, voting_list = VotingList} ->
            case lists:keyfind(Id, #voting_detail.id, VotingList) of
                VotingDetail = #voting_detail{role_voting = RoleVotingList} ->
                    NewRoleVotingList = [{RoleId, VipLev, Flag} | RoleVotingList],
                    NewVotingDetail = VotingDetail#voting_detail{role_voting = NewRoleVotingList},
                    NewVotingList = lists:keystore(Id, #voting_detail.id, VotingList, NewVotingDetail),
                    NewVoting = Voting#voting{voting_list = NewVotingList},
                    update_voting(NewVoting);
                _ ->
                    skip
            end;
        _ ->
            skip
    end,
    {noreply, State};
do_handle_info(_Info, State) ->
    {noreply, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%每分钟检测是否有投票
detection() ->
    case get_voting() of
        %%正在投票过程
        #voting{id = Id} when Id > 0 ->
            skip;
        %%判断是否有新的投票 之前有投票过
        Voting = #voting{} ->
            init_new_voting(Voting);
        %%判断是否有新的投票 之前没有投票过
        _ ->
            init_new_voting()
    end.

%%启动服务器判断投票状态
load_voting() ->
    Now = date:unixtime(),
    case get_voting() of
        %%正在投票期间
        #voting{end_time = EndTime} when Now =< EndTime ->
            Ref = erlang:send_after((max(0, EndTime - Now)) * 1000, self(), voting_timeout),
            put(voting_timeout, Ref);
        %%正在公告期间 没发过邮件
        Voting = #voting{board_time = BoardTime, is_email = ?false} when Now =< BoardTime ->
            send_email(Voting),
            Ref = erlang:send_after((max(0, BoardTime - Now)) * 1000, self(), board_timeout),
            put(board_timeout, Ref);
        %%正在公告期间 发过邮件
        #voting{board_time = BoardTime} when Now =< BoardTime ->
            Ref = erlang:send_after((max(0, BoardTime - Now)) * 1000, self(), board_timeout),
            put(board_timeout, Ref);
        %%在关闭服务器前处于投票期，没发过邮件且投票时间过期
        Voting = #voting{id = Id, is_email = ?false, finish_id = IdList} when Id > 0 ->
            send_email(Voting),
            NewVoting = Voting#voting{id = 0, start_time = 0, end_time = 0, board_time = 0, is_email = ?false, finish_id = [Id | IdList]},
            update_voting(NewVoting);
        %%在关闭服务器前处于公告期，发过邮件且投票时间过期
        Voting = #voting{id = Id, finish_id = IdList} when Id > 0 ->
            NewVoting = Voting#voting{id = 0, start_time = 0, end_time = 0, board_time = 0, is_email = ?false, finish_id = [Id | IdList]},
            update_voting(NewVoting);
        %%判断是否有新的投票 之前有投票过
        Voting = #voting{} ->
            init_new_voting(Voting);
        %%判断是否有新的投票 之前没有投票过
        _ ->
            init_new_voting()
    end.

%%判断是否有新的投票 之前没有投票过
init_new_voting() ->
    Now = date:unixtime(),
    case [{Id, date:parse_time(StartTime), date:parse_time(EndTime), BoardTime} || {Id, StartTime, EndTime, PlatformList, BoardTime} <- merge_voting_data:get_voting(),
        Now >= date:parse_time(StartTime),
        Now =< date:parse_time(EndTime),
        lists:member({sys_env:get(platform), sys_env:get(zone_id)}, PlatformList)] of
        [{NowId, NowStartTime, NowEndTime, NowBoardTime} | _Rest] ->
            RealBoardTime = NowEndTime + NowBoardTime * 3600,
            NewVoting = #voting{platform_zone = {sys_env:get(platform), sys_env:get(zone_id)}, id = NowId, start_time =  NowStartTime, end_time = NowEndTime, board_time = RealBoardTime, voting_list = [#voting_detail{id = NowId}]},
            Ref = erlang:send_after((max(0, NowEndTime - Now)) * 1000, self(), voting_timeout),
            put(voting_timeout, Ref),
            update_voting(NewVoting),
            role_group:apply(world, {?MODULE, ready, []});
        _ ->
            skip
    end.

%%判断是否有新的投票 之前有投票过
init_new_voting(Voting = #voting{voting_list = VotingList}) ->
    Now = date:unixtime(),
    case [{Id, date:parse_time(StartTime), date:parse_time(EndTime), BoardTime} || {Id, StartTime, EndTime, PlatformList, BoardTime} <- merge_voting_data:get_voting(),
        Now >= date:parse_time(StartTime),
        Now =< date:parse_time(EndTime),
        lists:member({sys_env:get(platform), sys_env:get(zone_id)}, PlatformList)] of
        [{NowId, NowStartTime, NowEndTime, NowBoardTime} | _Rest] ->
            RealBoardTime = NowEndTime + NowBoardTime * 3600,
            NewVoting = Voting#voting{id = NowId, start_time =  NowStartTime, end_time = NowEndTime, board_time = RealBoardTime, is_email = ?false, voting_list = [#voting_detail{id = NowId} | VotingList]},
            Ref = erlang:send_after((max(0, NowEndTime - Now)) * 1000, self(), voting_timeout),
            put(voting_timeout, Ref),
            update_voting(NewVoting),
            role_group:apply(world, {?MODULE, ready, []});
        _ ->
            skip
    end.

%%投票检测条件
check_vote_cond(RoleId, RegTime, Lev) ->
    LimitLev = ?level_limit,
    LimitRoleTime = ?day_s(?role_time_limit),
    Now = date:unixtime(),
    case get_voting() of
        #voting{} when Lev < LimitLev ->
            {false, ?T("等级不足，无法投票")};
        #voting{} when Now < RegTime + LimitRoleTime ->
            {false, ?T("创号时间不足，无法投票")};
        #voting{id = Id, end_time = EndTime, voting_list = VotingList} when Id > 0, Now =< EndTime ->
            case lists:keyfind(Id, #voting_detail.id, VotingList) of
                #voting_detail{role_voting = RoleVoting} ->
                    case lists:keyfind(RoleId, 1, RoleVoting) of
                        {RoleId, _, _} ->
                            {false, ?T("你已经投过票了")};
                        _ ->
                            ok
                    end;
                _ ->
                    {false, ?T("当前不能投票")}
            end;
        #voting{id = Id, board_time = BoardTime} when Id > 0, Now =< BoardTime ->
            {false, ?T("当前在公告期，不能投票")};
        _ ->
            {false, ?T("当前本服没有合服投票")}
    end.

%%投票结束发邮件
send_email(Voting = #voting{id = Id, voting_list = VotingList}) ->
    case lists:keyfind(Id, #voting_detail.id, VotingList) of
        #voting_detail{role_voting = RoleVoting} ->
            {_, _, AgreePoints, DisAgreePoints} = vote_result(RoleVoting, 0, 0, 0, 0),
%%            AgreeRadio = AgreePoints / max(1, (AgreePoints + DisAgreePoints)) * 100,
%%            MailAgreeRadio = util:round(AgreeRadio),
            MailAgreeRadio = util:round((AgreePoints - DisAgreePoints) / max(1, (AgreePoints + DisAgreePoints)) * 100),
            Now = date:unixtime(),
            Content =
                case MailAgreeRadio < 0 of
                    true ->
                        color:msg(?T("尊敬的冒险者您好！本次合服调查已经结束，投票结果已经产生，您所在的服务器~ts的合服意愿的支持率为~ts，详情可前往主界面中调查问卷入口查看（仅当天可查看），合服与否请以后续游戏公告通知为准。感谢您的参与，祝您游戏愉快！"), [{blue, sys_env:get(zone_name)}, {green, ?T("小于0%")}]);
                    _ ->
                        color:msg(?T("尊敬的冒险者您好！本次合服调查已经结束，投票结果已经产生，您所在的服务器~ts的合服意愿的支持率为~ts~ts，详情可前往主界面中调查问卷入口查看（仅当天可查看），合服与否请以后续游戏公告通知为准。感谢您的参与，祝您游戏愉快！"), [{blue, sys_env:get(zone_name)}, {green, MailAgreeRadio}, {green, ?T("%")}])
                end,
            mail:global_send(#gmail{id = {voting, Id},
                subject = ?T("合服调查投票结束通知"), end_time = Now + ?day_s(7), conds = [{login_time_end, Now + ?day_s(1)}, {reg_time_end, Now}],
                content = Content}),
            NewVoting = Voting#voting{is_email = ?true},
            update_voting(NewVoting);
        _ ->
            skip
    end.

%%计算结果 (同意人数，不同意人数，同意点数，不同意点数)
vote_result([], AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints) ->
    {AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints};
vote_result([{_, Vip, ?true} | Rest], AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints) ->
    Point = ?vote_point,
    case merge_voting_data:get_vip_points(Vip) of
        VipPoint when is_integer(VipPoint) ->
            vote_result(Rest, AgreeNum + 1, DisAgreeNum, Point + VipPoint + AgreePoints, DisAgreePoints);
        _ ->
            vote_result(Rest, AgreeNum + 1, DisAgreeNum, Point + AgreePoints, DisAgreePoints)
    end;
vote_result([{_, Vip, _} | Rest], AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints) ->
    Point = ?vote_point,
    case merge_voting_data:get_vip_points(Vip) of
        VipPoint when is_integer(VipPoint) ->
            vote_result(Rest, AgreeNum, DisAgreeNum + 1, AgreePoints, Point + VipPoint + DisAgreePoints);
        _ ->
            vote_result(Rest, AgreeNum, DisAgreeNum + 1, AgreePoints, Point + DisAgreePoints)
    end;
vote_result(_, AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints) ->
    {AgreeNum, DisAgreeNum, AgreePoints, DisAgreePoints}.

%%  获取投票期间活跃人数
get_alive_num(StartTime, EndTime) ->
    Now = date:unixtime(),
    LastTime = Now - 86400 * 7,
    case db:get_one("select count(*) from role where (logout_time >= ? and logout_time <= ?) or (login_time >= ? and login_time <= ?) and lev > 70 and reg_time <= ?", [StartTime, EndTime, StartTime, EndTime, LastTime], 60000) of
        {ok, Num} ->
            Num;
        _ ->
            0
    end.

%%初始化
load_data() ->
    %%版本转换
    case dets:first(voting) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(voting,
                fun(C) ->
                    case voting_ver:do(C) of
                        {false, Reason} ->
                            ?ERR("合服投票数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            update_voting(NewC),
                            continue
                    end
                end
            )
    end.