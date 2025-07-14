%%----------------------------------------------------
%  HTTP上报
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(log_http).
-behaviour(gen_server).
-export([guild_sync/1, partner_comment_sync/1, send_getui/4, send/2, info/1, start_link/0]).
-export([do_send/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("guild.hrl").
-include("partner.hrl").

%% 联盟同步
guild_sync(#guild{id = {Gid, GSrvId}, name = GName, leader_name = LeaderName, lev = GLev, members_num = Num, sign = Sign, create_time = CreateTime}) ->
    [P, Zid] = string_util:explode(GSrvId, "_"),
    DataL = [{platform_name, list_to_binary(P)}, {gameserver_no, list_to_integer(Zid)}, {guild_id, Gid}, {guild_name, GName}, {chief_name, LeaderName}, {lv, GLev}, {role_num, Num}, {announcement, Sign}, {fund, 0}, {guild_create_time, CreateTime}],
    send("guild/info", DataL),
    ok.

%% 伙伴评论同步
partner_comment_sync(#partner_comment{comment_id = CommentId, rid = RId, name = Name, post_time = Time, partner_id = PartnerId, sid = RoleSid, account = Account, msg = Msg, like_num = LikeNum, no_like_num = N0LikeNum}) ->
    [P, Zid] = string_util:explode(RoleSid, "_"),
    #partner_base_data{name = PartnerName} = partner_data:get_base(PartnerId),
    DataL = [{platform_name, list_to_binary(P)}, {gameserver_no, list_to_integer(Zid)}, {comment_id, CommentId}, {partner_id, PartnerId}, {partner_name, PartnerName},
        {account, Account}, {account_name, log_util:account_name(Account)}, {role_id, RId}, {role_name, Name}, {comments, Msg}, {post_time, Time}, {like_num, LikeNum}, {unlike_num, N0LikeNum},
        {recommend, 2}, {type_id, 1}, {type_name, <<"英雄"/utf8>>}],
    send("comment/info", DataL),
    ok.

%% 给指定玩家推送信息
send_getui(<<>>, _Cid, _Title, _Content) ->
    ok;
send_getui(_AppId, <<>>, _Title, _Content) ->
    ok;
send_getui(_AppId, [], _Title, _Content) ->
    ok;
send_getui(AppId, CidList, Title, Content) when is_list(CidList) ->
    {L1, L2} = list_util:split(200, CidList),
    CidStr = color:bin_join(L1, <<",">>, <<>>),
    DataL = [{app_id, AppId}, {cid, CidStr}, {title, Title}, {content, Content}],
    send("message/pushToList", DataL),
    send_getui(AppId, L2, Title, Content);
send_getui(AppId, Cid, Title, Content) ->
    DataL = [{app_id, AppId}, {cid, Cid}, {title, Title}, {content, Content}],
    send("message/push", DataL),
    ok.

%% 发送日志
send(Type, DataL) -> info({send, Type, DataL}).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({send, Type, DataL}, State) ->
    do_send(Type, DataL),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

do_send(Type, DataL) ->
    try 
        Url = lists:concat(["http://", game_lib:oss_url(), "/index.php/", Type]),
        Time = date:unixtime(),
        Sign = string_util:md5(lists:concat([?b2l(?GAME_NAME), Time, ?OSS_KEY])),
        List = [{product_name, ?GAME_NAME}, {date_time, Time}, {sign, Sign} | DataL],
        Body = game_lib:to_url_body_str(List),
        _Ret = httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []),
        ?DEBUG("log_http_ret==~s?~ts ~w", [Url, Body, _Ret])
    catch
        T:X ->
            ?ERR("发送出错 Type:~w data:~w error:~w:~w:~w", [Type, DataL, T, X, erlang:get_stacktrace()])
    end.
