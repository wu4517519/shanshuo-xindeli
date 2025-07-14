%%----------------------------------------------------
%% 角色数据管理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_data).
-behaviour(gen_server).
-export([
        set_online/1
        ,set_offline/1
        ,update_power/1
        ,local_fetch/2
        ,local_save/2
        ,set_data_lock/2
        ,fetch_ext_dets/1
        ,dump/2
        ,dump/3
        ,sync_reg/1
        ,first_init/1
        ,save_base/1
        ,load_role_data/1
    ]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {list = [], reg_list = {[],[]}}).
-include("common.hrl").
-include("role.hrl").
-include("link.hrl").
-include("pos.hrl").
-include("trigger.hrl").
-include("login.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("timer.hrl").
-include("guild.hrl").
-include("friend.hrl").
-include("role_misc.hrl").
-define(DETS_NUM, 20).   %% 启动的DETS数量，注意此值在运行中的系统不可随便更改

load_role_data(Num) ->
    ?MODULE ! {load_role_data, Num}.

sys_load_role_data(Rid, SrvId) ->
    case catch role_data:local_fetch(by_id, {Rid, SrvId}) of
        {ok, normal, R} ->
            %% partner_rand_lib:login(R),
            formation_role_lib:login(R),
            ?INFO("加载角色数据: ~w : ~s", [Rid, SrvId]);
        _ -> skip 
    end.

set_online({Rid, SrvId}) ->
    db:execute("UPDATE role SET is_online = 1 where rid = ? and srv_id = ?", [Rid, SrvId]).

set_offline({Rid, SrvId}) ->
    db:execute("UPDATE role SET is_online = 0 where rid = ? and srv_id = ?", [Rid, SrvId]);
set_offline(all) ->
    db:execute("UPDATE role SET is_online = 0", [], ?sec_ms(60)).

%% 设置数据状态
set_data_lock({Rid, SrvId}, DStatus) ->
    db:execute("UPDATE role SET data_lock = ? where rid = ? and srv_id = ?", [DStatus, Rid, SrvId]).

%% 定期更新一下角色的战力
update_power(Role = #role{id = {Rid, SrvId}, lev = Lev, power = Power, max_power = MaxPower, arena_power = ArenaPower, arena_max_power = ArenaMaxPower}) when Lev >= 5 ->
    case put(last_power_save, {Lev, Power, MaxPower, ArenaPower, ArenaMaxPower}) of
        {Lev, Power, MaxPower, ArenaPower, ArenaMaxPower} -> skip;
        _ ->
            role_match:update(Role),
            guild_member:update(Role, sync),
            arena_mgr:sync_role(Role, power),
            arena_champion_mgr:sync_role(Role, power),
            sky_ladder_mgr:sync_role(Role, power),
            role_robot:sync_role(Role),
            invite_code:sync_info(Role),
            catch db:execute("UPDATE `role` SET power=?, max_power=?, arena_power=?, arena_max_power=? WHERE rid=? AND srv_id=?", [Power, MaxPower, ArenaPower, ArenaMaxPower, Rid, SrvId])
    end,
    ok;
update_power(_Role) ->
    ok.

%% 同步角色信息到注册服
sync_reg(#role{s_name = 0}) ->
    ok;
sync_reg(#role{account = Account, reg_channel = RegChannel, name = Name, lev = Lev, sex = Sex, career = Career, id = {Rid, SrvId}}) ->
    info({push_reg, {{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career}}).

do_push_reg({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career}) ->
    do_push_reg_1({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career}),
    do_push_reg_2({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career});
do_push_reg({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career, _}) ->
    do_push_reg_2({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career}).
do_push_reg_1({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career}) ->
    case game_lib:register_host() of
        "" -> skip;
        undefined -> skip;
        Host ->
            Url = binary_to_list(util:fbin("http://~s/index.php/role/set", [Host])),
            %% Url = "http://register.jstm.shiyuegame.com/index.php/role/set",
            AccGroup = login_rpc:acc_group(RegChannel),
            Key = "tP5^M1r(,<}nc52-<#.q>9m#2",
            Role = ejson:encode({[{name, Name},{lev, Lev}, {rid, Rid}, {srv_id, SrvId}, {sex, Sex}, {career, Career}, {login_time, date:unixtime()}, {reg_channel, RegChannel}]}),
            Sign = util:md5(lists:concat([?b2l(Account), ?b2l(Role), Key])),
            List = [{"account", Account}, {"role", Role}, {"sign", Sign}, {acc_group, AccGroup}],
            Body = game_lib:to_url_body_str(List),
            catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], [])
            %% ?INFO("Url:~s Sign:~s Role:~s Ret:~s", [Url, Key, Role, Ret])
    end.
do_push_reg_2({{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career}) ->
    case game_lib:register_host() of
        "regset-sszg.shiyuegame.com" ->
            Url = "https://register-new-sszg.shiyuegame.com/index.php/role/push",
            %% Url = "http://register.jstm.shiyuegame.com/index.php/role/set",
            AccGroup = login_rpc:acc_group(RegChannel),
            Key = "tP5^M1r(,<}nc52-<#.q>9m#2",
            Role = ejson:encode({[{name, Name},{lev, Lev}, {rid, Rid}, {srv_id, SrvId}, {sex, Sex}, {career, Career}, {login_time, date:unixtime()}, {reg_channel, RegChannel}]}),
            Sign = util:md5(lists:concat([?b2l(Account), ?b2l(Role), Key])),
            List = [{"account", Account}, {"role", Role}, {"sign", Sign}, {acc_group, AccGroup}],
            Body = game_lib:to_url_body_str(List),
            %% ?INFO("Url:~s Sign:~s Role:~s Ret:~s", [Url, Key, Role, Ret])
            catch httpc:request(post, {Url, [], "application/x-www-form-urlencoded", Body}, [{timeout, 5000}], []);
        _ -> skip 
    end.

%% 本地查找角色数据
local_fetch(Type, RoleId) ->
    case fetch_base(Type, RoleId) of
        {error, not_exists} -> {error, not_exists};
        {error, _E} -> {error, fetch_failure};
        {ok, Role0 = #role{id = Id, account = Acc, login = Login, name = Name, banned_time = BannedTime, interdict_time = InterdictTime, capacity = Capacity}} ->
            case fetch_ext(Id) of
                {error, not_exists} -> %% 该角色从未登录，角色数据需初始化
                    {ok, first, first_init(Role0)};
                {error, Else} -> %% 其它情况，也有可能是数据库访问不了
                    {error, Else};
                {ok, Role} ->
                    NRole = Role#role{
                        timer = #rtimer{}
                        ,login = Login
                        ,name = Name
                        ,account = Acc
                        ,banned_time = BannedTime
                        ,interdict_time = InterdictTime
                        ,capacity = Capacity
                        ,misc = #role_misc{}
                        ,misc_ext = load_misc_ext(RoleId)
                    },
                    {ok, normal, NRole}
            end
    end.

%% 保存数据
local_save(Type, Role = #role{id = {Rid, _}, type = role, pos = Pos, m_friend = MFriend, guild_bag = GuildBag, trigger = {TriId, _}}) ->
    R = Role#role{
        pid = 0
        ,s_event_pid = 0
        ,combat_pid = 0
        ,combat_replay_pid = 0
        ,ui_combat_type = 0
        ,combat_type_list = []
        ,pos = case is_record(Pos, pos) of
            true -> Pos#pos{map_pid = undefined, map_grid_pid = undefined};
            false -> Pos
        end
        ,login = undefined
        ,timer = undefined
        ,s_looks = []
        ,trigger = {TriId rem 1000000,[]}
        ,link = undefined
        ,misc = undefined
        ,misc_ext = undefined
        ,guild_bag = GuildBag#guild_bag{pid = 0}
        ,m_friend = MFriend#m_friend{list = []}
    },
    case Type of
        to_db ->
            save_base(Role),
            save_assets(Role),
            save_misc_ext(Role),
            case save_to_db(R) of
                {ok, _} ->
                    clean_cache(Role#role.id);
                _ ->
                    info({to_db, R#role.id}),
                    dets:insert(tab(Rid), R)
            end;
        _ ->
            dets:insert(tab(Rid), R)
    end;
local_save(_Type, _Role) ->
    ok.

%% @doc 导出指定的角色数据到文件中(支持跨服导出)
-spec dump(pos_integer(), bitstring()) -> ok | {error, term()}.
dump(Rid, SrvId) ->
    dump(Rid, SrvId, lists:concat([sys_env:get(root), "/role_", Rid, "_", bitstring_to_list(SrvId), ".txt"])).
dump(Rid, SrvId, File) ->
    case local_fetch(by_id, {Rid, SrvId}) of
        {error, Reason} -> {error, Reason};
        {ok, Role} ->
            case file:open(File, [write, raw]) of
                {ok, F} ->
                    file:write(F, io_lib:format("~p", [Role])),
                    file:close(F),
                    ok;
                Err -> Err
            end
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
    open_dets(?DETS_NUM),
    sync_to_db(?DETS_NUM),
    {ok, MaxId0} = db:get_one("select max(rid) from role", [], 30000),
    MaxId1 = sys_env:get(role_max_rid, 0),
    sys_env:set(role_max_rid, max(util:if_undefined(MaxId0, 0), MaxId1)),
    d_ets_lib:new_d_ets(role_misc_ext, "dets/role_misc_ext.dets", 1, set),
    d_ets_lib:new_d_ets(role_face_verify, "dets/role_face_verify.dets", 1, set),
    d_ets_lib:load_dets_to_ets(role_face_verify, undefined),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({load_role_data, Num}, State) ->
    Now = date:unixtime(),
    Time = Now - ?day_s(30),
    case db:get_all("select rid, srv_id  from role where login_time > ? and lev >= ? and power > ? order by power desc limit ?", [Time, 30, 50000, Num], 60000) of 
        {ok, L} -> 
            put(load_role_data, L),
            ?INFO("开始加载玩家数据:~w", [length(L)]),
            util:set_ms_timer(load_role_data_timer, util:rand(1, 3000), do_load_role_data);
        _ -> skip 
    end,
    {noreply, State};
handle_info(do_load_role_data, State) ->
    case erase(load_role_data) of 
        [[Rid,SrvId] | T] ->
            put(load_role_data, T),
            catch sys_load_role_data(Rid, SrvId),
            util:set_ms_timer(load_role_data_timer, util:rand(500, 5000), do_load_role_data);
        _ -> ?INFO("加载数据完成")
    end,
    {noreply, State};

%% 重新自动推送所有角色信息
handle_info(auto_push_reg, State) ->
    util:set_timer(push_reg_timer, util:rand(1, 300), do_auto_push_reg),
    {noreply, State};

handle_info(do_auto_push_reg, State = #state{reg_list = RegQ}) ->
    case db:get_all("select account, name, lev, sex, career, rid, srv_id, reg_channel from role where vip_lev > 0 or lev > 30 or login_time > 1582992000", [], 60000) of 
        {ok, L} ->
            L1 = [{{Rid,SrvId}, Account, RegChannel, Name, Lev, Sex, Career, auto_push} || [Account, Name, Lev, Sex, Career, Rid, SrvId, RegChannel] <- L],
            case RegQ of
                {[], []} -> erlang:send_after(500, self(), do_push_reg);
                _ -> pass 
            end,
            ?INFO("auto_push_reg=====~w", [length(L1)]),
            {noreply, State#state{reg_list = {[], L1}}};
        _Err -> 
            ?ERR("auto_push_reg==err=====~w", [_Err]),
            {noreply, State}
    end;

handle_info({push_reg, Info}, State = #state{reg_list = RegQ}) ->
    case RegQ of
        {[], []} -> erlang:send_after(500, self(), do_push_reg);
        _ -> pass 
    end,
    {noreply, State#state{reg_list = queue:in(Info, RegQ)}};

handle_info(do_push_reg, State = #state{reg_list = {[],[]}}) ->
    {noreply, State};
handle_info(do_push_reg, State = #state{reg_list = RegQ}) ->
    {{value, Info}, NewQ} = queue:out(RegQ),
    do_push_reg(Info),
    case time() of 
        {0, Min, _} when Min < 10 ->
            erlang:send_after(util:rand(1000, 10000), self(), do_push_reg);
        {0, Min, _} when Min < 20 ->
            erlang:send_after(util:rand(100, 2000), self(), do_push_reg);
        _ -> 
            erlang:send_after(100, self(), do_push_reg)
    end,
    {noreply, State#state{reg_list = NewQ}};

handle_info({to_db, Rid}, State = #state{list = List}) ->
    NewList = [Rid | lists:delete(Rid, List)],
    case List of
        [] -> erlang:send_after(30000, self(), to_db);
        _ -> skip
    end,
    {noreply, State#state{list = NewList}};

handle_info(to_db, State = #state{list = [{Rid, SrvId} | List]}) ->
    case dets:lookup(tab(Rid), {Rid, SrvId}) of
        [Role = #role{}] ->
            case save_to_db(Role) of
                {ok, _} -> clean_cache(Role#role.id);
                _ -> self() ! {to_db, {Rid, SrvId}}
            end;
        _ -> skip
    end,
    erlang:send_after(30000, self(), to_db),
    {noreply, State#state{list = List}};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("开始关闭", []),
    sync_to_db(?DETS_NUM),
    sys_env:save(role_max_rid),
    ?INFO("关闭完成", []),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% DETS
tab(1) -> role_data_1;
tab(2) -> role_data_2;
tab(3) -> role_data_3;
tab(4) -> role_data_4;
tab(5) -> role_data_5;
tab(6) -> role_data_6;
tab(7) -> role_data_7;
tab(8) -> role_data_8;
tab(9) -> role_data_9;
tab(10) -> role_data_10;
tab(11) -> role_data_11;
tab(12) -> role_data_12;
tab(13) -> role_data_13;
tab(14) -> role_data_14;
tab(15) -> role_data_15;
tab(16) -> role_data_16;
tab(17) -> role_data_17;
tab(18) -> role_data_18;
tab(19) -> role_data_19;
tab(20) -> role_data_20;
tab(N) when N > ?DETS_NUM -> tab(N rem ?DETS_NUM + 1).

%% 启动日志处理进程
open_dets(0) -> ok;
open_dets(N) ->
    dets:open_file(tab(N), [{file, lists:concat(["./dets/role_", N, ".dets"])}, {keypos, #role.id}, {type, set}]),
    open_dets(N - 1).

%% @doc 同步磁盘缓存中的数据到数据库中，在开机时处理
sync_to_db(0) -> ?INFO("所有DETS中的所有角色数据已经执行同步操作");
sync_to_db(N) ->
    Name = tab(N),
    case dets:first(Name) of
        '$end_of_table' -> ?INFO("[~ts]中没有角色数据需要同步到数据库", [Name]);
        _ ->
            put(role_ids, []),
            put(load_error, false),
            dets:traverse(Name,
                fun(Term) ->
                        case role_data_convert:do(Term, []) of
                            {error, Err} ->
                                ?ERR("[~ts]同步磁盘缓存数据到数据库时发生异常: ~w", [Name, Err]),
                                put(load_error, true);
                            {ok, Role} ->
                                case save_to_db(Role) of
                                    {ok, _} -> put(role_ids, [Role#role.id | get(role_ids)]);
                                    {error, Err} ->
                                        ?ERR("[~ts]中角色数据[~ts]同步到数据库时发生异常: ~w", [Name, Role#role.name, Err]),
                                        put(load_error, true)
                                end
                        end,
                        continue
                end
            ),
            case erase(load_error) of
                true ->
                    Num = length([clean_cache(RoleId) || RoleId <- erase(role_ids)]),
                    ?INFO("[~ts]中部分角色数据已经执行同步操作:~w", [Name, Num]);
                _ ->
                    dets:delete_all_objects(Name),
                    ?INFO("[~ts]中所有角色数据已经执行同步操作", [Name])
            end
    end,
    sync_to_db(N - 1).

%% 保存到数据库
save_to_db(R = #role{id = {Rid, SrvId}, name = Name, guild_bag = GuildBag}) ->
    case db:execute("replace into role_ext (rid, srv_id, data, guild_bag) values(?, ?, ?, ?)", [Rid, SrvId, util:term_to_string(R#role{guild_bag = undefined}), util:term_to_string(GuildBag)]) of
        {ok, Ret} ->
            {ok, Ret};
        {error, Err} ->
            ?ERR("[~s]的角色数据存入数据库时发生异常: ~w", [Name, Err]),
            {error, Err}
    end.

%% 保存角色基础数据到MySQL
save_base(Role = #role{id = {Rid, SrvId}, assets = Assets}) ->
    BaseL = [
        {banned_time, Role#role.banned_time}
        ,{interdict_time, Role#role.interdict_time}
        ,{name, Role#role.name}
        ,{sex, Role#role.sex}
        ,{career, Role#role.career}
        ,{lev, Role#role.lev}
        ,{login_time, (Role#role.login)#login.login_time}
        ,{logout_time, (Role#role.login)#login.logout_time}
        ,{login_ip, util:ip_to_binary((Role#role.link)#link.ip)}
        ,{is_online, Role#role.is_online}
        ,{power, Role#role.power}
        ,{max_power, Role#role.max_power}
        ,{arena_power, Role#role.arena_power}
        ,{arena_max_power, Role#role.arena_max_power}
        ,{identity, Role#role.identity}
        ,{face_id, Role#role.face_id}
        ,{data_lock, Role#role.data_lock}
        ,{device_id, Role#role.device_id}
        ,{device_type, Role#role.device_type}
        ,{getui_cid, Role#role.getui_cid}
        ,{idfa, Role#role.idfa}
        ,{os_name, Role#role.os_name}
        ,{app_name, Role#role.app_name}
        ,{package_name, Role#role.package_name}
        ,{package_version, Role#role.package_ver}
        ,{capacity, Role#role.capacity}
        ,{vip_lev,   Role#role.m_vip#m_vip.lev}
        ,{gold_acc, Assets#assets.gold_acc}
        ,{gold, Assets#assets.gold}
        ,{net_type, Role#role.net_type}
        ,{carrier_name, Role#role.carrier_name}
        ,{os_ver, Role#role.os_ver}
    ],
    case db:update(role, BaseL, [{rid, Rid}, {srv_id, SrvId}]) of
        {error, Why} -> 
            ?ERR("~w,~s 更新基本信息失败:~w, ~w", [Rid, SrvId, BaseL, Why]),
            {error, Why};
        {ok, _Affected} -> ok
    end.
%% 保存角色资产类数据到MySQL
save_assets(_Role = #role{id = {Rid, SrvId}, assets = Assets}) ->
    KVList = [
        {rid, Rid}
        ,{srv_id, SrvId}
        ,{exp, Assets#assets.exp}
        ,{coin, Assets#assets.coin}
        ,{gold, Assets#assets.gold}
        ,{gold_acc, Assets#assets.gold_acc}
        ,{coupon, Assets#assets.red_gold}
    ],
    case db:replace(role_assets, KVList) of
        {error, Why} -> {error, Why};
        {ok, _} -> ok
    end.

%% 保存杂项数据
save_misc_ext(#role{id = RoleId, misc_ext = Ext}) ->
    case maps:size(Ext) > 0 of 
        true ->
            d_ets_lib:save_d_ets(role_misc_ext, {RoleId, Ext});
        _ -> ok 
    end.

%% @doc 清除指定角色数据的磁盘缓存
clean_cache({Rid, _SrvId} = RoleId) ->
    dets:delete(tab(Rid), RoleId).

%% @spec fetch_base(Type, Id) -> {ok, #rbase{}} | {error, term()}
%% Type = by_id | by_name
%% Id = {Rid, SrvId} | bitstring()
%% @doc 根据角色名称或角色ID从MySQL查找角色基础数据
%% <div>注意: 当有多个同名角色存在时会导致加载失败</div>
fetch_base(by_id, {Rid, SrvId}) ->
    Sql = "select rid, srv_id, banned_time, interdict_time, channel, reg_channel, account, name, sex, career, lev, login_time, logout_time, identity,reg_ip, face_id, reg_time, data_lock, capacity, reg_idfa, reg_os_name, reg_app_name, reg_package_name, reg_package_version from role where rid = ? and srv_id = ?",
    do_fetch_base(Sql, [Rid, SrvId]);
fetch_base(by_name, Name) ->
    Sql = "select rid, srv_id, banned_time, interdict_time, channel, reg_channel, account, name, sex, career, lev, login_time, logout_time, identity,reg_ip, face_id, reg_time, data_lock, capacity, reg_idfa, reg_os_name, reg_app_name, reg_package_name, reg_package_version from role where name = binary ?",
    do_fetch_base(Sql, [Name]).

%% 执行查找
do_fetch_base(Sql, Args) ->
    case db:get_row(Sql, Args) of
        {error, undefined} -> {error, not_exists};
        {error, Why} -> {error, Why};
        {ok, [Id, SrvId, BannedTime, InterdictTime, Channel, RegChannel, Acc, NameReal, Sex, Career, Lev, LoginTime, LogoutTime, Identity, RegIp, FaceId, RegTime, LockTs, Capacity, RegIdfa, RegOsName, RegAppName, RegPackageName, RegPackageVer]} ->
            {ok, #role{id = {Id, SrvId}, banned_time = BannedTime, interdict_time = InterdictTime, channel = Channel, reg_channel = RegChannel, account = Acc, name = NameReal, sex = Sex, career = Career, lev = Lev,
                    login = #login{prev_login_time = LoginTime, prev_logout_time = LogoutTime}, identity = Identity, reg_ip = RegIp, face_id = FaceId
                    , reg_time = RegTime, data_lock = LockTs, capacity = Capacity
                    , reg_idfa = RegIdfa, reg_os_name = RegOsName, reg_app_name = RegAppName
                    , reg_package_name = RegPackageName, reg_package_ver = RegPackageVer
                }
            }
    end.

%% 从dets中查找
fetch_ext_dets({Rid, SrvId}) ->
    %% 先从磁盘缓存中查询，找不到时再从数据库中查询
    case catch dets:lookup(tab(Rid), {Rid, SrvId}) of
        %% 此处不能直接把查询到的角色数据当成#role{}，因为有可能版本不一致
        [Term] when is_tuple(Term) ->
            role_data_convert:do(Term, []);
        [] ->
            {error, not_exists};
        Err ->
            ?ERR("角色数据磁盘缓存异常: ~w", [Err]),
            {error, role_cache_exception}
    end.

%% 查询角色数据#role{}
fetch_ext({Rid, SrvId}) when is_integer(Rid) ->
    case fetch_ext_dets({Rid, SrvId}) of
        {error, not_exists} ->
            case db:get_row("select data, guild_bag from role_ext where rid = ? and srv_id = ?", [Rid, SrvId]) of
                {error, undefined} -> {error, not_exists};
                {ok, [Data, GuildData]} ->
                    case {util:string_to_term(Data), util:string_to_term(GuildData)} of
                        {{error, Why}, _} ->
                            ?ERR("~w的扩展数据无法正确转换成term(): ~w", [{Rid, SrvId}, Why]),
                            {error, fetch_failure};
                        {_, {error, Why}} ->
                            ?ERR("~w的扩展数据[guild_bag]无法正确转换成term(): ~w", [{Rid, SrvId}, Why]),
                            {error, fetch_failure};
                        {{ok, Term}, {ok, G}} ->
                            role_data_convert:do(Term, [{guild_bag, G}])
                    end;
                {error, Err} -> {error, Err}
            end;
        Ret ->
            Ret
    end.

%% 加载杂项数据
load_misc_ext(RoleId) ->
    case ets:lookup(role_misc_ext, RoleId) of 
        [{RoleId, Ext}]  -> Ext;
        _ -> 
            case dets:lookup(role_misc_ext, RoleId) of 
                [{RoleId, Ext}]  -> 
                    ets:insert(role_misc_ext, {RoleId, Ext}),
                    Ext;
                _ -> #{}
            end
    end.

%% 角色初始化
first_init(Role = #role{id = {_, SrvId}, career = _Career}) ->
    L = [P | _] = string_util:explode(SrvId, "_"),
    P1 = list_to_binary(P),
    R1 = Role#role{
        type = role
        ,platform = P1
        ,zone_id = ?l2i(lists:last(L))
        ,lev = 1
        ,assets = #assets{ver = ?assets_ver}
        ,timer = #rtimer{}
        ,guild_bag = #guild_bag{}
        ,misc = #role_misc{}
        ,face_id = role_face:def_face(Role#role{platform = P1})
        ,partner_bag = partner:init()
        ,p_bag = package:init(bag)
        ,p_eqm = package:init(eqm)
        ,pet_bag = package:init(pet)
        ,p_home = package:init(home)
        ,m_var = var:init()
        ,m_charge = charge:init()
        ,m_drama = drama:init()
        ,m_quest = quest:init()
        ,m_friend = friend:init()
        ,m_formation = formation_lib:init(Role)
        ,m_arena = arena:init()
        ,m_feat = feat:init()
        ,m_checkin = checkin:init()
        ,m_vip = vip:init()
        ,m_buff = role_buff:init()
        ,m_exchange = exchange:init()
        ,m_avatar = avatar:init()
        ,m_say = say:init()
        ,m_look = role_looks:init()
        ,m_dungeon = dungeon:init()
        ,m_boss = boss:init()
        ,m_recruit = recruit:init()
        ,m_honor = honor:init()
        ,m_adventure = adventure:init()
        ,m_lev_gift = lev_gift:init()
        ,m_power_gift = power_gift:init()
        ,m_star = star:init()
        ,m_star_tower = star_tower:init()
        ,m_market_silver = market_silver:init()
        ,m_wish = convert:init_wish()
        ,m_convert = convert:init()
        ,m_login_days = login_days:init()
        ,m_guild_dun = guild_dun_lib:init()
        ,m_star_divination = star_divination:init()
        ,m_month_card = month_card:init()
        ,m_guild_skill = guild_skill:init()
        ,m_endless = endless:init()
        ,m_dial = holiday_dial:init()
        ,m_days_ranks = days_rank:init()
        ,m_escort = escort:init()
        ,m_dun_stone = dungeon_stone:init()
        ,m_hallows = hallows:init()
        ,m_day_goals = day_goals:init()
        ,m_guild_quest = guild_quest:init()
        ,m_recruit_award = recruit_award:init()
        ,m_sky_ladder = sky_ladder:init()
        ,m_shipping = shipping:init()
        ,m_expedition = expedition:init()
        ,m_star_gift = star_gift:init()
        ,m_privilege = privilege:init()
        ,m_month_fund = month_fund:init()
        ,m_lanterm_festival = holiday_lanterm_festival:init()
        ,m_lanterm_adventure = holiday_lanterm_adventure:init()
        ,m_lanterm_adventure1 = holiday_lanterm_adventure1:init()
        ,m_lanterm_adventure2 = holiday_lanterm_adventure2:init()
        ,m_lanterm_adventure3 = holiday_lanterm_adventure3:init()
        ,m_invite_code = invite_code:init()
        ,m_arena_elite = arena_elite_lib:init()
        ,misc_ext = #{}
        ,m_element_temple = element_temple:init()
        ,m_halidom = halidom:init()
        ,m_holiday_dial = holiday_dial2:init()
        ,m_break_egg = holiday_break_egg:init()
        ,m_welfare = welfare:init()
        ,m_dun_heaven = dungeon_heaven_lib:init()
        ,m_holiday_boss = holiday_boss:init()
        ,m_war_order = holiday_war_order:init()
        ,m_holiday_holy = holiday_holy_eqm:init()
        ,m_week_card = week_card:init()
        ,m_holy_eqm_set = holy_eqm_set:init()
        ,m_arena_cluster = arena_cluster:init()
        ,m_holiday_snatch = holiday_snatch_lib:init()
        ,m_holiday_accumulate = holiday_accumulate:init()
        ,m_room = role_room:init()
        ,m_room_feat = room_feat:init()
        ,m_holiday_boss_new = holiday_boss_new:init()
        ,m_holiday_return = holiday_return:init()
        ,m_holiday_return_feat = holiday_return_feat:init()
        ,m_holiday_return_sign = holiday_return_sign:init()
        ,m_room_grow = room_grow:init()
        ,m_home = home:init()
        ,m_home_pet = home_pet_lib:init()
        ,backdrop_id = role_misc:def_backdrop()
        ,m_holiday_predict = holiday_predict:init()
        ,m_holiday_personal_gift = holiday_personal_gift:init()
        ,m_resonate = resonate_lib:init()
        ,m_resonate_extract = resonate_extract:init()
        ,m_sprite_hatch = sprite_hatch:init()
        ,m_sprite_tree = sprite_tree:init()
        ,m_holiday_term_begins = holiday_term_begins:init()
        ,m_holiday_petard = holiday_petard:init()
        ,m_encounter = encounter:init()
        ,m_holiday_merge_goal = holiday_merge_goal_mgr:init()
        ,m_arena_team = arena_team_lib:init()
        ,m_monopoly_maps = monopoly_maps:init()
        ,m_training_camp = training_camp:init()
        ,m_weekly = role_weekly:init()
        ,m_arena_peak_champion = arena_peak_champion_lib:init()
        ,m_arena_elite_war_order = arena_elite_war_order:init()
        ,m_holiday_fire_gift = holiday_fire_gift:init()
        ,m_holiday_personal_fire_gift = holiday_personal_fire_gift:init()
        ,m_secret_dun = secret_dun:init()
        ,m_holiday_return_new = holiday_return_new:init()
        ,m_holiday_charge_rebate = holiday_charge_rebate:init()
        ,m_holiday_charge_reset = holiday_charge_reset:init()
        ,m_holiday_optional_lottery = holiday_optional_lottery:init()
        ,m_holiday_lucky_dog = holiday_lucky_dog_lib:init()
        ,m_holiday_nian = holiday_nian:init()
        ,m_holiday_time_award = holiday_time_award:init()
        ,m_holiday_valentines = holiday_valentines:init()
        ,m_planes = planes:init()
        ,m_planes_war_order = planes_war_order:init()
        ,m_new_war_order = holiday_new_war_order:init()
        ,m_face = role_face:init()
        ,m_subscriber = subscriber:init()
        ,m_holiday_dime = holiday_dime:init()
        ,m_holiday_valentine_boss = holiday_valentine_boss:init()
        ,m_personal_push = personal_push_gift:init()
        ,m_holiday_new_week_card = holiday_new_week_card:init()
        ,m_holiday_arena_team = holiday_arena_team_lib:init()
        ,m_holiday_practise_tower = holiday_practise_tower_lib:init()
    },
    case P1 == <<"verifyios">> of
        true ->
            partner:init_role_partner(R1);
        _ ->
            R1
    end.
%%    R1.
%%%%    partner:init_role_partner(R1).
