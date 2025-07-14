%%----------------------------------------------------
%   英雄评论
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_comment_mgr).
-behaviour(gen_server).
-export([get_comment/3, do_cast/1, set_sys_ban/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_id}).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("say.hrl").

set_sys_ban(Bool) ->
    sys_env:save(sys_ban_rename, Bool),
    role_group:pack_send(world, 10907, {util:int_bool(Bool)}),
    ok.

%% 评论id
-define(partner_comment_id, sys_env:update_counter(partner_comment_id, 1)).

%% @doc 获取指定英雄统计信息
-spec get_comment(non_neg_integer(), non_neg_integer(), non_neg_integer()) -> tuple().
get_comment(Bid, Start, Num) ->
    case cluster_lib:call(center, ets, lookup, [partner_comment, Bid]) of
        [{Bid, LikeNum, List}] ->
            PushList = do_sublist(lists:keysort(#partner_comment.like_num, List), Start, Num),
            {LikeNum, PushList};
        _ -> {0, []}
    end.

%% @doc 给中央服发送异步消息
-spec do_cast(tuple()) -> ok | {false, string}.
do_cast(Arg) ->
    case cluster_lib:cast(center, partner_comment_mgr, cast, [Arg]) of
        true -> ok;
        _ -> {false, ?T("操作失败")}
    end.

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
    dets:open_file(partner_comment, [{file, "./dets/partner_comment.dets"}, {keypos, 1}]),
    ets:new(partner_comment, [set,named_table, public, {keypos, 1}]),
    dets:to_ets(partner_comment, partner_comment),
    %% 初始化伙伴评论ID计数器
    case sys_env:get(partner_comment_id) of
        CommentId when is_integer(CommentId) -> ignore;
        _ -> sys_env:set(partner_comment_id, 1)
    end,
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast({set_like, Bid}, State) ->
    case ets:lookup(partner_comment, Bid) of
        [{Bid, Num, List}] ->
            ets:insert(partner_comment, {Bid, Num+1, List});
        _ ->
            ets:insert(partner_comment, {Bid, 1, []})
    end,
    {noreply, State};

handle_cast({publish_comment, Bid, CommentDataT}, State) ->
    NextId = ?partner_comment_id,
    CommentData = CommentDataT#partner_comment{comment_id = NextId},
    case ets:lookup(partner_comment, Bid) of
        [{Bid, Num, List}] ->
            ets:insert(partner_comment, {Bid, Num, [CommentData|List]});
        _ ->
            ets:insert(partner_comment, {Bid, 0, [CommentData]})
    end,
    log_http:partner_comment_sync(CommentData),
    {noreply, State};

handle_cast({to_like_comment, Bid, CommentId, Type}, State) ->
    case ets:lookup(partner_comment, Bid) of
        [{Bid, Num, List}] ->
            case lists:keyfind(CommentId, #partner_comment.comment_id, List) of
                Comment = #partner_comment{like_num = Num1, no_like_num = Num2} ->
                    NewComment = 
                        case Type of
                            ?true -> Comment#partner_comment{like_num = Num1 + 1};
                            _ -> Comment#partner_comment{no_like_num = Num2 + 1}
                        end,
                    NewList = lists:keystore(CommentId, #partner_comment.comment_id, List, NewComment),
                    log_http:partner_comment_sync(NewComment),
                    update(partner_comment, {Bid, Num, NewList}, all);
                _ ->
                    ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

%% 平台增加评论点赞数
handle_cast({adm, Bid, CommentId, 1, AddNum}, State) ->
    case ets:lookup(partner_comment, Bid) of
        [{Bid, Num, List}] ->
            case lists:keyfind(CommentId, #partner_comment.comment_id, List) of
                Comment = #partner_comment{like_num = Num1} ->
                    NewComment = Comment#partner_comment{like_num = Num1 + AddNum},
                    NewList = lists:keystore(CommentId, #partner_comment.comment_id, List, NewComment),
                    log_http:partner_comment_sync(NewComment),
                    update(partner_comment, {Bid, Num, NewList}, all);
                _ ->
                    ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

%% 平台删除评论
handle_cast({adm, Bid, CommentId, _, _}, State) ->
    case ets:lookup(partner_comment, Bid) of
        [{Bid, Num, List}] ->
            NewList = lists:keydelete(CommentId, #partner_comment.comment_id, List),
            update(partner_comment, {Bid, Num, NewList}, all);
        _ ->
            ok
    end,
    {noreply, State};

%% 封号时删除评论
handle_cast({do_delete_by_interdict, RoleId}, State) ->
    Fun = fun({Bid, Num, List}, Acc) ->
        NewList = [T || T = #partner_comment{rid = Rid, sid = Sid} <- List, {Rid, Sid} =/= RoleId],
        [{Bid, Num, NewList} | Acc]
    end,
    NewPartnerComment = ets:foldl(Fun, [], partner_comment),
    update(partner_comment, NewPartnerComment, all),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 重新设置禁言规则
handle_info({reset_sys_ban_rename, Flag}, State) ->
    ?INFO("修改防改名状态 ~w", [Flag]),
    sys_env:save(sys_ban_rename, Flag),
    catch big_world_lib:cast(all, ?MODULE, set_sys_ban, [Flag]),
    {noreply, State};
handle_info({reset_sys_ban_channel, all}, State) ->
    self() ! {reset_sys_ban_channel, ?say_channel_list},
    {noreply, State};
handle_info({reset_sys_ban_channel, List}, State) ->
    ?INFO("修改禁聊天频道状态 ~w", [List]),
    sys_env:save(sys_ban_channel, List),
    catch big_world_lib:cast(all, sys_env, save, [sys_ban_channel, List]),
    {noreply, State};
handle_info({sync_sys_ban_rename, SrvId}, State) ->
    Flag = sys_env:get(sys_ban_rename, false),
    catch big_world_lib:cast(all, ?MODULE, set_sys_ban, [Flag]),
    List = sys_env:get(sys_ban_channel, []),
    catch cluster_lib:cast(SrvId, sys_env, save, [sys_ban_channel, List]),
    ?INFO("~w同步禁言规则~w ~w", [SrvId, Flag, List]),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:delete_all_objects(partner_comment),
    dets:insert(partner_comment, ets:tab2list(partner_comment)),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%-------------------------
%% 内部方法
%%-------------------------
%% 更新ets/dets
update(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).
%% 列表分割
do_sublist(List, Start0, Num) ->
    Start = util:check_range(Start0, 1, max(1,length(List))),
    lists:sublist(List, Start, Num).
