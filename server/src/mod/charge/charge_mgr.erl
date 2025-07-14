%%----------------------------------------------------
%  充值管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(charge_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0, sync_charge_log/1, reload_role_charge_sn/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc 重载指定角色订单
reload_role_charge_sn(Rid, SrvId) ->
    cast({reload_role_charge_sn, Rid, SrvId}),
    ok.

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:new(charge_sn, [set, named_table, public, {keypos, 1}]),
    ets:new(charge_sn_fail, [set, named_table, public, {keypos, 1}]),
    {ok, L} = db:get_all("select rid, srv_id, sn from mod_charge where status = 0", [], 180000),
    [ets:insert(charge_sn, {Sn, Rid, SrvId}) || [Rid, SrvId, Sn] <- L],
    util:set_timer(charge_loop, 120, loop),
    util:set_timer(day_sync_log, date:next_diff({3,30,0}) + util:rand(1, 3600), sync_log),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

%% 重载指定角色订单
handle_cast({reload_role_charge_sn, Rid, SrvId}, State) ->
    try
        {ok, L} = db:get_all("select rid, srv_id, sn from mod_charge where rid=? and srv_id=? and status = 0", [Rid, SrvId], 60000),
        ?INFO("重载指定角色[~w]订单L:~w", [{Rid, SrvId}, L]),
        deal_loop(L)
    catch
        Type:Err ->
            ?ERR("重载指定角色[~w]订单错误[Type:~w][Err:~w]", [{Rid, SrvId}, Type, Err]),
            ok
    end,
    {noreply, State};
handle_cast(_Msg, State) ->
    {noreply, State}.

%% 循环处理订单
handle_info(loop, State) ->
    Now = date:unixtime(),
    case db:get_all("select rid, srv_id, sn from mod_charge where status = 0 and ctime > ? limit 100", [Now - 1864000]) of
        {ok, Data} ->
            deal_loop(Data);
        _Err ->
            ?ERR("循环处理订单失败:~w", [_Err])
    end,
    util:set_timer(charge_loop, 120, loop),
    {noreply, State};

handle_info(sync_log, State) ->
    sync_charge_log(2),
    util:set_timer(day_sync_log, date:next_diff({3,30,0}) + util:rand(1, 3600), sync_log),
    {noreply, State};

handle_info(gm_sync_log, State) ->
    util:set_timer(gm_sync_log, util:rand(1, 7200), {do_gm_sync_log, 1}),
    {noreply, State};

handle_info({do_gm_sync_log, Id}, State) ->
    ?INFO("同步充值日志:Id:~w", [Id]),
    case do_gm_sync_log(Id) of
        {ok, finish} ->
            ?INFO("同步充值日志完成:~w", [Id]),
            ok;
        {ok, NewId} ->
            ?INFO("同步充值日志未结束:Id:~w NewId:~w", [Id, NewId]),
            util:set_ms_timer(gm_sync_log, util:rand(300, 5000), {do_gm_sync_log, NewId})
    end,
    {noreply, State};

%% 处理失败 延时处理订单
handle_info({delay_check, Sn, DealTime}, State) ->
    ets:insert(charge_sn_fail, {Sn, DealTime}),
    erlang:send_after(60000, self(), {do_delay_check, Sn, DealTime}),
    {noreply, State};
handle_info({do_delay_check, Sn, DealTime}, State) ->
    ?INFO("订单处理失败，延时重新处理 sn:~s deal_time=~w", [Sn, DealTime]),
    case ets:member(charge_sn_fail, Sn) of 
        true ->
            ets:delete(charge_sn_fail, Sn),
            db:execute("update mod_charge set status = 0 where sn =? and time_deal = ?", [Sn, DealTime]);
        _-> pass 
    end,
    {noreply, State};


handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭:~w", [_Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 循环处理订单
deal_loop([]) -> ok;
deal_loop([[Rid, SrvId, Sn] | T]) ->
    ets:insert(charge_sn, {Sn, Rid, SrvId}),
    role_lib:cast(by_id, {Rid, SrvId}, {charge, pay, [Sn, loop]}),
    deal_loop(T).

sync_charge_log(Days) ->
    Time = date:unixtime() - ?day_s(Days),
    case db:get_all("select r.rid, r.srv_id, c.channel, r.login_ip, r.account, r.name, r.lev, r.vip_lev, r.career, r.sex, idfa, device_type, getui_cid, login_time, sn, currency_type, money, c.gold, package_id, pay_channel, category, c.ctime from mod_charge c, role r where c.rid=r.rid and c.srv_id = r.srv_id and c.status = 1 and c.ctime > ? ", [Time]) of
        {ok, Data} ->
            ?INFO("同步充值日志:day:~w num:~w", [Days, length(Data)]),
            do_log(Data);
        _ ->
            ok
    end.
do_gm_sync_log(Id) ->
    MaxId = Id + 2000,
    case db:get_all("select r.rid, r.srv_id, c.channel, r.login_ip, c.account, c.name, c.lev, r.vip_lev, r.career, r.sex, idfa, device_type, getui_cid, login_time, sn, currency_type, money, c.gold, package_id, pay_channel, category, c.ctime from mod_charge c, role r where c.rid=r.rid and c.srv_id = r.srv_id and c.status = 1 and c.id >= ? and c.id < ? ", [Id, MaxId]) of
        {ok, []} ->
            case db:get_one("select max(id) from mod_charge") of
                {ok, MaxId1} when MaxId > MaxId1 ->
                    {ok, finish};
                _ ->
                    {ok, MaxId} 
            end;
        {ok, Data} ->
            ?INFO("同步充值日志:Id:~w MaxId:~w length:~w", [Id, MaxId, length(Data)]),
            do_log(Data),
            {ok, MaxId};
        _ ->
            {ok, Id}
    end.
do_log([]) ->
    ok;
do_log([[Rid, SrvId, Channel, Ip, Account, Name, Lev, VipLev, Career, Sex, Idfa, DeviceType, GetuiCid, LoginT, Sn, CurrencyType, Money, Gold, PackageId, PayChannel, PayCateGory, PayTime] | T]) ->
    L = [P | _] = string_util:explode(SrvId, "_"),
    Platform = list_to_binary(P),
    ZoneId = ?l2i(lists:last(L)),
    Log = #{
        "product_name" => ?GAME_NAME,
        "header_type" => <<"payment">>,
        "platform_name" => Platform,
        "gameserver_no" => ZoneId,
        "ip" => Ip,
        "date_time" => log_util:date_time(date:seconds_to_datetime(PayTime)),
        "account_id" => Account,
        "account_name" => Account,
        "chr_id" => util:fbin("~w_~s", [Rid, SrvId]),
        "chr_name" => Name,
        "chr_level" => Lev,
        "chr_level_vip" => VipLev,
        "career" => log_util:career_name(Career),
        "gender" => log_util:sex_name(Sex),
        "device_id" => Idfa,
        "device_type" => DeviceType,
        "device_key" => GetuiCid,
        "os" => <<>>,
        "carrier" => <<>>,
        "net_type" => <<>>,
        "resolution" => <<>>,
        "session_id" => util:fbin("~w_~s_~w", [Rid, SrvId, LoginT]),
        order_id => Sn,
        currency_type => CurrencyType,
        currency_amount => Money,
        pay_category => PayCateGory,
        package_name => util:to_binary(PackageId),
        pay_channel => PayChannel,
        virtual_amount => Gold,
        "channel_name" => Channel
     },
    log_mgr:write(Log),
    do_log(T).
