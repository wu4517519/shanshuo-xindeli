%%----------------------------------------------------
%  公会纺一管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_mgr).
-behaviour(gen_server).
-export([
    apply_list/1
    ,get_role_apply/1
    ,del_role_apply/1
    ,save/1
    ,ver/1
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {next_id = 0, srv_id = <<>>}).
-include("common.hrl").
-include("guild.hrl").
-include("guild_dun.hrl").
-include("role.hrl").
-include("guild_marketplace.hrl").
-include("monopoly_dungeons.hrl").

%% 保存公会
-spec save(#guild{}) -> ok.
save([]) -> ok;
save([G | T]) ->
    save(G),
    save(T);
save(G) ->
    dets:insert(guild_list, G#guild{cache = undefined}),
    ok.

%% @doc 获取公会申请列表
-spec apply_list(guild_id()) -> [#guild_apply{}].
apply_list(GuildId) ->
    case catch ets:lookup(guild_apply, GuildId) of
        L = [#guild_apply{} | _] -> L;
        _ -> []
    end.

%% @doc 获取角色申请公会列表
-spec get_role_apply(role_id()) -> [#guild_apply{}].
get_role_apply(RoleId) ->
    ets:match_object(guild_apply, #guild_apply{id = RoleId, _='_'}).

%% @doc 删除指定角色申请
-spec del_role_apply(role_id()) -> ok.
del_role_apply(RoleId) ->
    ets:match_delete(guild_apply, #guild_apply{id = RoleId, _='_'}).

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
    %% 好友基础信息
    dets:open_file(guild_list, [{file, "./dets/guild.dets"}, {keypos, #guild.id}]),
    ets:new(guild_list, [set, named_table, public, {keypos, #guild.id}]),
    ets:new(guild_member, [set, named_table, public, {keypos, 1}]),
    ets:new(guild_member_quit, [set, named_table, public, {keypos, 1}]),
    ets:new(guild_leader, [set, named_table, public, {keypos, 1}]),
    ets:new(guild_pids, [set, named_table, public, {keypos, 1}]),
    ets:new(guild_apply, [duplicate_bag,named_table, public, {keypos, #guild_apply.gid}]),
    %% 成员红包
    dets:open_file(guild_mem_red_packet, [{file, "./dets/guild_mem_red_packet.dets"}, {keypos, #g_mem_red_packet.id}]),
    ets:new(guild_mem_red_packet, [set,named_table, public, {keypos, #g_mem_red_packet.id}]),
    d_ets_lib:load_dets_to_ets(guild_mem_red_packet, fun(D) -> red_packet_ver(D) end),
    %% 合并申请
    dets:open_file(guild_merge, [{file, "./dets/guild_merge.dets"}, {keypos, #g_merge.gid}]),
    ets:new(guild_merge, [set,named_table, public, {keypos, #g_merge.gid}]),
    dets:to_ets(guild_merge, guild_merge),
    %% 公会日志
    ets:new(guild_log, [set, named_table, public, {keypos, #guild_log.key}]),
    dets:open_file(guild_log, [{file, "./dets/guild_log.dets"}, {keypos, #guild_log.key}]),
    dets:to_ets(guild_log, guild_log),
    %% 公会提醒
    ets:new(guild_notice, [set, named_table, public, {keypos, 1}]),
    %%公会宝库
    dets:open_file(guild_marketplace, [{file, "./dets/guild_marketplace.dets"}, {keypos, #guild_marketplace.id}]),
    ets:new(guild_marketplace, [set, named_table, public, {keypos, #guild_marketplace.id}]),
    do_init_guild_marketplace(),
    ets:new(guild_marketplace_pids, [set, named_table, public, {keypos, 1}]),

    %%万圣奇境boss
    dets:open_file(monopoly_dungeons, [{file, "./dets/monopoly_dungeons.dets"}, {keypos, #monopoly_dungeons.id}]),
    ets:new(monopoly_dungeons, [set, named_table, public, {keypos, #monopoly_dungeons.id}]),
    do_init_monopoly_dungeons(),
    ets:new(monopoly_dungeons_pids, [set, named_table, public, {keypos, 1}]),

    NextId = do_init(),
    do_init_dun(),
%%    util:set_timer(hour_timer, date:next_hour(), hour_timer),
    State = #state{next_id = NextId, srv_id = sys_env:get(server_id)},
    guild:apply(async, all, {60000, 120000, {log_http, guild_sync, []}}),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%% 创建会公
handle_call({create, G = #guild{name = Gname}}, _From, State = #state{next_id = NextId, srv_id = SrvId}) ->
    GnameStr = list_to_binary(string:to_upper(binary_to_list(Gname))),
    case get({guild_name, GnameStr}) of
        undefined ->
            Gid = {NextId, SrvId},
            NewG = G#guild{id = Gid},
            case guild:start_link(NewG, create) of
                {ok, GuildPid} ->
                    put({guild_name, GnameStr}, ?true),
                    dets:insert(guild_list, NewG),
                    guild_dun:start_link(guild_dun_lib:init(Gid)),
                    guild_secret_area_mgr:info({init, Gid}),
                    guild_marketplace:init_marketplace(Gid),
                    monopoly_dungeons:init_dungeons(Gid),
                    {reply, {ok, GuildPid, Gid}, State#state{next_id = NextId + 1}};
                Err ->
                    %% dets:delete(guild_list, Gid),
                    ?ERR("创建公会时启动失败:~w", [Err]),
                    {reply, {?false, ?T("公会启动失败")}, State}
            end;
        _ ->
            {reply, {false, ?T("已经存在同名的公会")}, State}
    end;

%% 公会改名
handle_call({rename, GPid, Gname}, _From, State) ->
    GnameStr = list_to_binary(string:to_upper(binary_to_list(Gname))),
    case get({guild_name, GnameStr}) of
        undefined ->
            case guild:apply(sync, GPid, {guild_handle, apply_rename, [Gname]}) of
                {false, Msg} ->
                    {reply, {false, Msg}, State};
                ok ->
                    put({guild_name, GnameStr}, ?true),
                    {reply, ok, State}
            end;
        _ ->
            {reply, {false, ?T("已经存在同名的公会")}, State}
    end;

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 整点定时器
handle_info(hour_timer, State) ->
    guild:apply(async, all, {100, 5000, {guild_handle, maintain, []}}),
    util:set_timer(hour_timer, date:next_hour(), hour_timer),
    {noreply, State};

handle_info({'EXIT', Pid, Reason}, State) when Reason =/= normal andalso Reason =/= disband ->
    case guild_lib:info(by_pid, Pid) of
        {ok, G = #guild{name = Gname}} ->
            ?ERR("收到公会[~ts]异常退出信息:~w", [Gname, Reason]),
            case guild:start_link(G, start) of
                {ok, _Gpid} -> ok;
                _Err -> ?ERR("重启公会[~ts]失败:~w", [Gname, _Err])
            end;
        _Err ->
            case guild_dun_mgr:get_guild_dun_by_pid(Pid) of
                {ok, GDun = #guild_dun{}} ->
                    guild_dun:start_link(GDun);
                _Err2 ->
                    ?ERR("接收到公会异常退出信息 不能重启, 原因:~w 公会:~w 公会副本:~w", [Reason, _Err, _Err2])
            end
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State = #state{next_id = NextId}) ->
    ?INFO("开始关闭"),
    L = guild_lib:list(),
    save(L),
    dets:insert(guild_log, ets:tab2list(guild_log)),
    sys_env:save(guild_next_id, NextId),
    ?INFO("完成关闭"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 初始化公会
do_init() ->
    put(next_id, sys_env:get(guild_next_id, 1)),
    Fun = fun(G) ->
        {ok, NewG} = ver(G),
        {ok, _Pid} = guild:start_link(NewG, start),
        continue
    end,
    dets:traverse(guild_list, Fun),
    erase(next_id).

%% 初始化公会副本
do_init_dun() ->
    Fun = fun(G) ->
        {ok, _Pid} = guild_dun:start_link(G),
        continue
    end,
    dets:traverse(guild_dun, Fun).

%%版本转换公会宝库
do_init_guild_marketplace() ->
    %%版本转换
    case dets:first(guild_marketplace) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(guild_marketplace,
                fun(C) ->
                    case guild_marketplace_ver:do(C) of
                        {false, Reason} ->
                            ?ERR("公会宝库数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            guild_marketplace:update_data(NewC, all),
                            continue
                    end
                end
            )
    end.

%%版本转换万圣奇境Boss
do_init_monopoly_dungeons() ->
    %%版本转换
    case dets:first(monopoly_dungeons) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(monopoly_dungeons,
                fun(C) ->
                    case monopoly_dungeons_ver:do(C) of
                        {false, Reason} ->
                            ?ERR("万圣奇境boss数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            monopoly_dungeons:update_data(NewC, all),
                            continue
                    end
                end
            )
    end.

%% 数据版本转换
ver({guild, Ver = 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp}) ->
    ver({guild, Ver + 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, []});
ver({guild, Ver = 2, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket}) ->
    WarBoxEndTime = 0,
    WarRelust = 0,
    WarBox = [],
    WarSign = [],
    ver({guild, Ver + 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign});
ver({guild, Ver = 3, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign}) ->
    DayVar = [],
    ver({guild, Ver + 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar});
ver({guild, Ver = 4, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar}) ->
    ViceLeaderMail = 0,
    NormalMail = 0,
    ver({guild, Ver + 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar, ViceLeaderMail, NormalMail});
ver({guild, Ver = 5, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar, ViceLeaderMail, NormalMail}) ->
    Vitality = 0,
    ver({guild, Ver + 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar, ViceLeaderMail, NormalMail, Vitality});
ver({guild, Ver = 6, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar, ViceLeaderMail, NormalMail, Vitality}) ->
    ApplyPower = 0,
    ver({guild, Ver + 1, Id, Name, Lev, Exp, DayExp, Pid, LeaderName, LeaderId, Members, MembersNum, MembersMax, NextId, Sign, ApplyLev, ApplyType, RecruitNum, Cache, Sync, CreateTime, Power, RenameTime, LockTime, DonateExp, RedPacket, WarBoxEndTime, WarRelust, WarBox, WarSign, DayVar, ViceLeaderMail, NormalMail, Vitality, ApplyPower});
ver(G = #guild{id = {Gid, _}, name = Gname, lev = GLev, members = Members, members_max = MemMax, ver = ?GUILD_VER}) ->
    put(next_id, max(Gid + 1, get(next_id))),
    GnameStr = list_to_binary(string:to_upper(binary_to_list(Gname))),
    put({guild_name, GnameStr}, ?true),
    {ok, NewMembers} = mems_ver(Members, []),
    #guild_data{num = MaxNum} = guild_data:get(GLev),
    NewMemMax = max(MemMax, MaxNum),
    {ok, G#guild{members = NewMembers, members_max = NewMemMax}};
ver(_G) ->
    error.

%% 成员数据版本转换
mems_ver([], L) ->
    {ok, lists:reverse(L)};
mems_ver([M | T], L) ->
    {ok, NewM} = mem_ver(M),
    mems_ver(T, [NewM | L]).
mem_ver({guild_member, Ver = 1, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime}) ->
    ActiveLev = 0,
    mem_ver({guild_member, Ver + 1, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev});
mem_ver({guild_member, Ver = 2, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev}) ->
    DayDonateType = 0,
    DayDonateTime = 0,
    mem_ver({guild_member, Ver + 1, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime});
mem_ver({guild_member, Ver = 3, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime}) ->
    DayDunTime = 0,
    DayWarTime = 0,
    mem_ver({guild_member, Ver + 1, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime, DayDunTime, DayWarTime});
mem_ver({guild_member, Ver = 4, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime, DayDunTime, DayWarTime}) ->
    LookId = 0,
    mem_ver({guild_member, Ver + 1, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime, DayDunTime, DayWarTime, LookId});
mem_ver({guild_member, Ver = 5, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime, DayDunTime, DayWarTime, LookId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    mem_ver({guild_member, Ver + 1, Id, Pid, Name, Face, Lev, Sex, Power, Post, VipLev, Online, JoinTime, LoginTime, Donate, DayDonate, AvatarBid, RedPacketNum, RedPacketPrice, RedPacketTime, RedPacketRecvNum, RedPacketRecvTime, ActiveLev, DayDonateType, DayDonateTime, DayDunTime, DayWarTime, LookId, FaceUpdateTime, FaceFile});
mem_ver(M = #guild_member{ver = ?GUILD_MEM_VER}) ->
    {ok, M#guild_member{pid = 0, online = ?false}};
mem_ver(_M) ->
    error.

red_packet_ver({g_mem_red_packet, Id, RoleId, Name, FaceId, AvatarBid, Post, Type, Num, MaxNum, Val, MaxVal, List, Mems, StartTime, EndTime, MsgId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    red_packet_ver({g_mem_red_packet, Id, RoleId, Name, FaceId, AvatarBid, Post, Type, Num, MaxNum, Val, MaxVal, List, Mems, StartTime, EndTime, MsgId, FaceUpdateTime, FaceFile});
red_packet_ver(G = #g_mem_red_packet{mems = Mems}) ->
    NewMems = [red_packet_mem_ver(I) || I <- Mems],
    {ok, G#g_mem_red_packet{mems = NewMems}}.

red_packet_mem_ver({RoleId, Name, FaceId, AvatarBid, Post, GetVal, Now}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    {RoleId, Name, FaceId, AvatarBid, Post, GetVal, Now, FaceUpdateTime, FaceFile};
red_packet_mem_ver({RoleId, Name, FaceId, AvatarBid, Post, GetVal, Now, FaceUpdateTime, FaceFile}) ->
    {RoleId, Name, FaceId, AvatarBid, Post, GetVal, Now, FaceUpdateTime, FaceFile}.
