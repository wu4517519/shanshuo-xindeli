%%----------------------------------------------------
%% 个推进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(getui_mgr).
-behaviour(gen_server).
-export([
    sync_cache/1
    ,send_msg/3
    ,get_appid/2
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("getui.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 同步角色个推信息
-spec sync_cache(#role{}) -> ok.
sync_cache(#role{id = Id, getui_cid = GetuiCid, package_name = PackageName, os_name = OsName}) ->
    ets:insert(getui_role, #getui_role{id = Id, getui_cid = GetuiCid, package_name = PackageName, os_name = OsName}),
    ok.

%% @doc 给指定玩家发送个推信息
-spec send_msg(role_id(), binary(), binary()) -> ok.
send_msg({Rid, SrvId}, Title, Content) when Rid > 0 ->
    case ets:lookup(getui_role, {Rid, SrvId}) of 
        [] ->
            case db:get_row("select getui_cid, package_name, os_name from role where rid=? and srv_id=?", [Rid, SrvId]) of 
                {ok, [GetuiCid, PackageName, OsName]} ->
                    log_http:send_getui(get_appid(OsName, PackageName), GetuiCid, Title, Content),
                    ets:insert(getui_role, #getui_role{id = {Rid, SrvId}, getui_cid = GetuiCid, package_name = PackageName, os_name = OsName});
                _ ->
                    ok 
            end;
        [#getui_role{getui_cid = GetuiCid, package_name = PackageName, os_name = OsName}] ->
            log_http:send_getui(get_appid(OsName, PackageName), GetuiCid, Title, Content) 
    end;
send_msg(_RoleId, _Title, _Content) ->
    ok.

%% @doc 根据包名取个推APPID
%% get_appid(_OsName, <<"com.mxmsl.mdm">>) -> <<"TeDmaGBvzWASNFNewA4dA2">>;
get_appid(_OsName, <<"com.sygame.sszg.release">>) -> <<"GK2TtBv9uP62VJ0SVINhqA">>;
get_appid(_OsName, <<"com.sygame.sszg.demo">>) -> <<"GK2TtBv9uP62VJ0SVINhqA">>;
get_appid(_OsName, <<"com.sygame.sszg.dev">>) -> <<"ymgvArDEPrAMDbbXHDDoi7">>;
get_appid(_OsName, <<"com.sysszgml.sy">>) -> <<"R0fNIkmuLj7VN3kEXylSJ6">>;
get_appid(<<"android">>, _PackageName) -> <<"R0fNIkmuLj7VN3kEXylSJ6">>;
get_appid(_OsName, _PackageName) -> <<>>.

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
    ets:new(getui_role, [set, named_table, public, {keypos, #getui_role.id}]),
    d_ets_lib:new_d_ets(getui_msg, "dets/getui_msg.dets", #getui_msg.id, set),
    d_ets_lib:load_dets_to_ets(getui_msg, undefined),
    util:set_timer(check_getui_msg, 600, check_getui_msg),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% @doc 检查个推信息超时
handle_info(check_getui_msg, State) ->
    {Hour, _Minu, _Sec} = time(),
    case Hour > 0 andalso Hour < 8 of 
        false ->
            Now = date:unixtime(),
            Ms = ets:fun2ms(fun(I = #getui_msg{timeout = Timeout}) when Now >= Timeout -> I end),
            L = ets:select(getui_msg, Ms),
            notice_msg(L),
            ?DEBUG("检查个推消息:~w", [length(L)]);
        _ -> pass 
    end,
    util:set_timer(check_getui_msg, 600, check_getui_msg),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    d_ets_lib:resave_ets(getui_msg, ets:tab2list(getui_msg)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 通知玩家 个推信息
notice_msg([]) ->
    ok;
notice_msg([GetuiMsg = #getui_msg{id = Id} | T]) ->
    ets:delete(getui_msg, Id),
    getui:deal_getui_msg(GetuiMsg),
    notice_msg(T).
