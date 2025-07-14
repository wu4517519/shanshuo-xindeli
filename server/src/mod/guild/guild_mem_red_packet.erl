%%----------------------------------------------------
%  公会成员红包
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_mem_red_packet).
-export([
    load/1
    ,check/1
    ,disband/1
    ,push_list/1
    ,push_list/2
    ,push_red_packet_info/1
    ,list/1
    ,del/2
    ,send/5
    ,fire/2
    ,item_send/2
    ,apply_send/2
    ,recv/2
    ,apply_recv/2
    ,recv_rank/1
    ,day_recv_num/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("var.hrl").
-include("vip.hrl").
-include("trigger.hrl").
-include("avatar.hrl").

%% @doc 开机启动加载红包数据
-spec load(#guild{}) -> ok.
load(Guild) ->
    check(Guild),
    ok.

%% @doc 定时检查处理
-spec check(#guild{}) -> ok.
check(#guild{id = Gid, pid = GPid}) ->
    spawn(fun() ->
                  Now = date:unixtime(),
                  L = list(Gid),
                  [del(Gid,Id, Mems) || #g_mem_red_packet{id = {_, Id}, end_time = EndTime, mems = Mems} <- L, Now >= EndTime],
                  NextTime = lists:min([?guild_red_packet_timeout | [EndTime - Now || #g_mem_red_packet{end_time = EndTime} <- L, EndTime > Now]]),
                  guild:apply(async, GPid, {NextTime * 1000, {?MODULE, check, []}}),
                  ?DEBUG("下次检查红包时间;~w:~w", [Gid, NextTime])
          end),
    ok.

%% @doc 清空公会红包 公会解散时调用
-spec disband(guild_id()) -> ok.
disband(Gid) ->
    ets:match_delete(guild_mem_red_packet, #g_mem_red_packet{id = {Gid, '_'}, _ = '_'}),
    dets:match_delete(guild_mem_red_packet, #g_mem_red_packet{id = {Gid, '_'}, _ = '_'}).

%% @doc 删除红包处理
-spec del(guild_id(), Id::pos_integer()) -> ok.
del(Gid, Id, Mems) ->
    del(Gid,Id),
    case util:keys_sort([{asc, 7}, 6], Mems) of
        [{RoleId, _, _, _, _, _, _, _, _}|_] ->
            room_feat_mgr:info({guild_mem_red_do_feat, RoleId}),
            ok;
        _ -> ok
    end.
del(Gid, Id) ->
    ets:delete(guild_mem_red_packet, {Gid, Id}),
    dets:delete(guild_mem_red_packet, {Gid, Id}),
    ok.

%% @doc 推送所有红包信息
-spec push_list(#role{}) -> ok.
push_list(#role{id = RoleId, guild_bag = #guild_bag{id = Gid}}) ->
    L = list(Gid),
    L1 = [to_cli(I, RoleId) || I <- L],
    sys_conn:pack_send(13534, {0, L1}),
    ok.

-spec push_list(role_id(), guild_id()) -> ok.
push_list(RoleId, Gid) ->
    L = list(Gid),
    L1 = [to_cli(I, RoleId) || I <- L],
    role:pack_send(RoleId, 13534, {0, L1}),
    ok.

%% 红包发送次数状况
-spec push_red_packet_info(#role{}) -> ok.
push_red_packet_info(Role = #role{guild_bag = #guild_bag{id = GuildId}}) ->
    List = case guild_lib:elem(GuildId, #guild.red_packet) of
               {ok, RedPacket} -> RedPacket;
               _ -> []
           end,
    role:pack_send(Role, 13546, {List}),
    ok.

to_cli(#g_mem_red_packet{id = {_, Id}, type = Type, post = Post, name = Name, num = Num, max_num = MaxNum, max_val = MaxVal, end_time = Time, mems = Mems, msg_id = MsgId}, RoleId) ->
    Flag = util:if_true(lists:keymember(RoleId, 1, Mems), ?true, ?false),
    {Id, Type, Name, Post, Num, MaxNum, MaxVal, Time, Flag, MsgId}.

%% @doc 获取当前公会所有红包
-spec list(guild_id()) -> list().
list(Gid) ->
    ets:match_object(guild_mem_red_packet, #g_mem_red_packet{id = {Gid,'_'}, _ = '_'}).

%% @doc 发放成员红包
-spec send(#role{}, Type :: non_neg_integer(), Num :: pos_integer(), MsgId :: pos_integer(), Arg :: pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
send(Role = #role{id = RoleId, name = Name, guild_bag = GuildBag = #guild_bag{pid = GPid, send_num = SendNum}}, Type, _Num, _MsgId, Arg) when is_pid(GPid) ->
    case guild_data:mem_red_packet(Type) of
        Data = #{val := MaxVal, assets := Assets, num := Num} ->
            case sys_env:get(sys_ban_rename, false) of
                true ->
                    {false, ?T("功能维护中，暂时关闭，请谅解")};
                _ ->
                    case check_send_cond(Role, Data, Arg) of
                        {ok, #{loss_cfg := LossCfg}} ->
                            Reward = maps:get(reward, Data, []),
                            Loss = format:val_to_loss(LossCfg, guild_mem_red_packet),
                            Gain = format:val_to_gain(Reward, guild_mem_red_packet),
                            GL = Loss ++ Gain,
                            case role_gain:do_notice(Role, GL) of
                                {ok, Role1} ->
                                    Now = date:unixtime(),
                                    NewSendNum = SendNum + 1,
                                    DaySendNum = var:get_var(Role1, day, ?var_day_guild_mem_red_packet_send, 0),
                                    NewDaySendNum = DaySendNum + 1,
                                    NewGuildBag = GuildBag#guild_bag{send_num = NewSendNum, send_time = Now},
                                    Role2 = Role1#role{guild_bag = NewGuildBag},
                                    Role3 = var:set_var(Role2, day, ?var_day_guild_mem_red_packet_send, NewDaySendNum),
                                    RedList = rand_red_packet(Num, MaxVal),
                                    EndTime = ?guild_red_packet_timeout + Now,
                                    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                                    Red = #g_mem_red_packet{rid = RoleId, name = Name, type = Type, max_num = Num, max_val = MaxVal, list = RedList, start_time = Now, end_time = EndTime, face_update_time = FaceUpdateTime, face_file = FaceFile},
                                    NRole = role_trigger:fire([#evt_guild_mem_red_packet_send{type = Type}, #evt_guild_mem_red_packet_price{type = Type, max_val = MaxVal, assets = Assets}], Role3),
                                    guild:apply(async, GPid, {?MODULE, apply_send, [{Red, NewSendNum}]}),
                                    log:log_gain(GL, Role, NRole, ?log_guild_mem_red_packet, util:fbin(?LS("发红包type:~w,num:~w,arg:~w"), [Type, Num, Arg])),
                                    {ok, NRole, #{day_send_num => NewDaySendNum}};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        {false, Msg} ->
                            {false, Msg}
                    end 
            end;
        _ ->
            {false, ?T("没有该红包类型配置")}
    end;
send(_Role, _Type, _Num, _MsgId, _Arg) ->
    {false, ?T("请先加入一个公会")}.

%% 直购红包
-spec fire(#role{}, map()) -> {ok, #role{}}.
fire(Role = #role{id = RoleId, name = Name, guild_bag = GuildBag = #guild_bag{pid = GPid, send_num = SendNum}}, Opt = #{package_id := PackageId, sn:=Sn, money:=Money, currency_type := CurrencyType}) ->
    case guild_data:charge(PackageId) of
        {Type, _} ->
            DaySendNum = day_send_num(Role, Type),
            case guild_data:mem_red_packet(Type) of
                Data = #{assets := AssetsAtom, val := MaxVal, num := Num} ->
                    Reward = maps:get(reward, Data, []),
                    Limit = maps:get(limit, Data, 99),
                    case Limit > DaySendNum of
                        true ->
                            GL = format:val_to_gain(Reward, guild_mem_red_packet),
                            case role_gain:do_notice(Role, GL) of
                                {ok, Role1} ->
                                    Now = date:unixtime(),
                                    NewSendNum = SendNum + 1,
                                    RDaySendNum = var:get_var(Role1, day, ?var_day_guild_mem_red_packet_send, 0),
                                    NewDaySendNum = RDaySendNum + 1,
                                    NewGuildBag = GuildBag#guild_bag{send_num = NewSendNum, send_time = Now},
                                    Role2 = Role1#role{guild_bag = NewGuildBag},
                                    Role3 = var:set_var(Role2, day, ?var_day_guild_mem_red_packet_send, NewDaySendNum),
                                    RedList = rand_red_packet(Num, MaxVal),
                                    EndTime = ?guild_red_packet_timeout + Now,
                                    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                                    Red = #g_mem_red_packet{rid = RoleId, name = Name, type = Type, max_num = Num, max_val = MaxVal, list = RedList, start_time = Now, end_time = EndTime, face_update_time = FaceUpdateTime, face_file = FaceFile},
                                    Gold = charge_lib:currency_to_gold(CurrencyType, Money),
                                    NRole = role_trigger:fire([#evt_pay{gold = Gold, info = #{gold => Gold, package_id => 0, currency_type => rmb, money => 0, sn => <<>>, data_mod => charge_data}}, #evt_pay_acc{gold = Gold},
                                        #evt_guild_mem_red_packet_send{type = Type}, #evt_guild_mem_red_packet_price{type = Type, max_val = MaxVal, assets = AssetsAtom}], Role3),
                                    guild:apply(async, GPid, {?MODULE, apply_send, [{Red, NewSendNum}]}),
                                    log:log_gain(GL, Role, NRole, ?log_guild_mem_red_packet, util:fbin(?LS("直购发红包type:~w,num:~w"), [Type, Num])),
                                    {ok, NRole};
                                {false, #loss{msg = Msg}} ->
                                    ?ERR("【~ts】发送红包失败【~w】", [Role#role.name, Msg]),
                                    {ok, Role}
                            end;
                        _ ->
                            {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                            notice:alert(?T("红包发送已超出限制次数，为您转换为等额钻石")),
                            log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("联盟红包已超出限制，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                            {ok, NRole}
                    end;
                _ ->
                    ?ERR("【~ts】没有找到该红包的配置【~w】", [Role#role.name, Type]),
                    {ok, NRole, _} = charge_lib:to_gold(Role, Opt),
                    log:log_assets(gold, Role, NRole, ?log_charge, util:fbin("联盟红包无法发送，改为充值:money=~w,sn=~ts package_id=~w", [Money, Sn, PackageId])),
                    {ok, NRole}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 每日发红包次数
-spec day_send_num(#role{}, pos_integer()) -> integer().
day_send_num(#role{guild_bag = #guild_bag{id = GuildId}}, Id) ->
    case guild_lib:elem(GuildId, #guild.red_packet) of
        {ok, RedPacket} ->
            {_, Num} = list_util:keyfind(Id, 1, RedPacket, {Id, 0}),
            Num;
        _ -> 0
    end.

%% @doc 检查发放成员红包条件
check_send_cond(Role, Data = #{id := Id}, Arg) ->
    MaxSendNum = maps:get(limit, Data, 0),
    DaySendNum = day_send_num(Role, Id),
    case DaySendNum >= MaxSendNum of
        false ->
            LossItem = maps:get(loss_item, Data, []),
            LossAssets = maps:get(loss_assets, Data, []),
            LossCfg = case Arg =:= 1 of    % 1表示消耗道具，其它表示消耗资产
                          true -> LossItem;
                          _ -> LossAssets
                      end,
            case LossCfg of
                [_ | _] ->
                    {ok, #{loss_cfg => LossCfg, day_send_num => DaySendNum}};
                _ ->
                    {false, ?T("无法使用该方式发送红包")}
            end;
        _ ->
            {false, ?T("今天发红包次数已达上限")}
    end.

%% @doc 道具发红包
-spec item_send(#role{}, tuple()) -> {ok, #role{}} | {false, bitstring()}.
item_send(Role = #role{id = RoleId, name = Name, guild_bag = GuildBag = #guild_bag{pid = GPid, send_num = SendNum}}, {Type, Val, Num}) when is_pid(GPid) ->
    case guild_data:mem_red_packet(Type) of
        #{assets := AssetsAtom} ->
            Now = date:unixtime(),
            NewSendNum = SendNum + 1,
            Role1 = Role#role{guild_bag = GuildBag#guild_bag{send_num = NewSendNum, send_time = Now}},
            {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
            Red = #g_mem_red_packet{rid = RoleId, name = Name, type = Type, max_num = Num, max_val = Val, list = rand_red_packet(Num, Val), start_time = Now, end_time = ?guild_red_packet_timeout + Now, face_update_time = FaceUpdateTime, face_file = FaceFile},
            NRole = role_trigger:fire([#evt_guild_mem_red_packet_send{type = Type}, #evt_guild_mem_red_packet_price{type = Type, max_val = Val, assets = AssetsAtom}], Role1),
            guild:apply(async, GPid, {?MODULE, apply_send, [{Red, SendNum + 1}]}),
            notice:alert(?T("发送红包成功")),
            {ok, NRole};
        _ ->
            {false, ?T("红包类型错误")}
    end;
item_send(_Role, _Info) ->
    ?DEBUG("item_send===~w", [_Info]),
    {false, ?T("你没有公会")}.

%% @doc 发送红包
-spec apply_send(#guild{}, tuple()) -> ok | {ok, #guild{}} | {sync, #guild{}} | {nosync, #guild{}}.
apply_send(Guild = #guild{id = Gid, pid = GPid, next_id = NextId, members = Members, name = GuildName, red_packet = RedPacket}, {Red = #g_mem_red_packet{rid = RoleId, name = Name, start_time = Time, type = Type}, SendNum}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{red_packet_price = OldPrice, post = Post, face = FaceId, avatar_bid = AvatarBid} ->
            Price = case guild_data:mem_red_packet(Type) of
                        #{price := PriceT} -> PriceT;
                        _ -> 0
                    end,
            NewM = M#guild_member{red_packet_time = Time, red_packet_price = OldPrice + Price, red_packet_num = SendNum},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewRed = Red#g_mem_red_packet{id = {Gid, NextId}, face_id = FaceId, avatar_bid = AvatarBid, post = Post},
            {_, RedPacketNum} = list_util:keyfind(Type, 1, RedPacket, {Type, 0}),
            NewRedPacket = lists:keystore(Type, 1, RedPacket, {Type, RedPacketNum + 1}),
            spawn(fun() ->
                          ets:insert(guild_mem_red_packet, NewRed),
                          dets:insert(guild_mem_red_packet, NewRed),
                          guild_member:pack_send(GPid, all, 13534, {1, [to_cli(NewRed, null)]}),
                          guild_member:pack_send(GPid, all, 13546, {NewRedPacket}),
                          #{name := RedName} = guild_data:mem_red_packet(Type),
                          FmtArgs = [{name, RoleId, Name}, {string, {red, RedName}}, {href, {?click_type_guild_mem_red_packet, deep_green, [NextId], ?T("【抢红包】")}}],
                          notice:broadcast(guild, {GPid, true}, sys_guild, color:msg(?T("~ts慷慨解囊，发出一个~ts，大家快来抢，手快有手慢无！~ts"), FmtArgs)),
                          Msg = util:fbin(?T("在公会中发出了一个~ts。"), [RedName]),
                          guild_handle:add_guild_log(RoleId, Name, GPid, Msg, ?guild_oth_log),
                          case lists:member(Type, [3, 4]) of
                              true ->
                                  SpecFmtArgs = [{name, RoleId, Name}, GuildName, {string, {red, RedName}}],
                                  notice:broadcast(rumor_left_top, color:msg(?T("~ts在公会【~ts】里豪爽地发出一个~ts"), SpecFmtArgs)),
                                  ok;
                              _ -> ok
                          end
                  end),
            NewGuild = Guild#guild{next_id = NextId + 1, members = NewMembers, red_packet = NewRedPacket},
            {ok, NewGuild};
        _ -> ok
    end.

%% @doc 领取红包
-spec recv(#role{}, pos_integer()) -> {false, bitstring()} | {ok, #role{}, tuple()}.
recv(Role = #role{name = RoleName, id = RoleId, guild_bag = GuildBag = #guild_bag{id = Gid, pid = GPid, recv_num = RecvNum}}, Id) when is_pid(GPid) ->
    MaxRecvNum = guild_data:get_const(red_packet_get),
    DayRecvNum = day_recv_num(Role),
    case DayRecvNum >= MaxRecvNum of
        false ->
            Now = date:unixtime(),
            case ets:lookup(guild_mem_red_packet, {Gid, Id}) of
                [Red = #g_mem_red_packet{list = []}] ->
                    sys_conn:pack_send(13534, {2, [to_cli(Red, RoleId)]}),
                    {false, ?T("红包已被抢空")};
                [#g_mem_red_packet{end_time = EndTime}] when EndTime < Now ->
                    {false, ?T("红包已过期")};
                [Red = #g_mem_red_packet{rid = TarRoleId}] ->
                    case update_recv(Role, Red, Id, Now) of
                        {ok, NewRed = #g_mem_red_packet{type = Type}, GetVal} ->
                            case RoleId =:= TarRoleId of
                                false ->
                                    notice:alert(TarRoleId, util:fbin(?T("~ts眼疾手快抢到了你的红包！"), [color:format({name, RoleId, RoleName})]));
                                _ ->
                                    skip
                            end,
                            #{assets := AssetsAtom, name := RedName} = guild_data:mem_red_packet(Type),
                            broadcast_recv(Role, NewRed, Id, AssetsAtom, RedName),
                            GL = [#gain{label = AssetsAtom, val = GetVal}],
                            case role_gain:do(Role, GL) of
                                {ok, Role1} ->
                                    NewGuildBag = GuildBag#guild_bag{recv_num = RecvNum + 1},
                                    NewDayRecvNum = DayRecvNum + 1,
                                    Role2 = Role1#role{guild_bag = NewGuildBag},
                                    Role3 = var:set_var(Role2, day, ?var_day_guild_mem_red_packet_recv, NewDayRecvNum),
                                    NRole = role_trigger:fire(#evt_guild_red_packet_reward{type = Type}, Role3),
                                    log:log_gain(GL, Role, NRole, ?log_guild_mem_red_packet, util:fbin(?LS("领红包type:~w,id:~w"), [Type, Id])),
                                    PushFun = fun(R, NRed) -> sys_conn:pack_send(13534, {2, [to_cli(NRed, R#role.id)]}), ok end,
                                    guild_member:mems_apply(GPid, all, {PushFun, [NewRed]}),
                                    guild:apply(async, GPid, {?MODULE, apply_recv, [{RoleId, RecvNum + 1, Now}]}),
                                    {ok, NRole, #{type => Type, get_val => GetVal, day_recv_num => NewDayRecvNum}};
                                _ ->
                                    {false, ?T("领取红包失败")}
                            end;
                        {false, Msg} ->
                            {false, Msg}
                    end;
                _ ->
                    ?ERR("[~ts]不存在的红包Gid:~w, Id:~w", [Role#role.name, Gid, Id]),
                    {false, ?T("不存在的红包")}
            end;
        true ->
            {false, ?T("今天领取红包次数已达上限")}
    end;
recv(_Role, _Id) ->
    {false, ?T("你没有公会")}.

%% @doc 今日领取红包数量
-spec day_recv_num(#role{}) -> integer().
day_recv_num(Role) ->
    var:get_var(Role, day, ?var_day_guild_mem_red_packet_recv, 0).

%% @doc 广播领取红包传闻
broadcast_recv(#role{guild_bag = #guild_bag{pid = GPid}}, #g_mem_red_packet{rid = TarRoleId, name = TName, list = [], mems = MemList}, Id, AssetsAtom, RedName) ->
    case util:keys_sort([{asc, 7}, 6], MemList) of
        [{BestRoleId, BestName, BestVal, _} | _] ->
            FmtArgs = [
                {name, TarRoleId, TName}, {string, {red, RedName}}, {name, BestRoleId, BestName},
                {string, {orange, BestVal}}, {assets, AssetsAtom},
                {href, {?click_type_guild_show_red_packet, deep_green, [Id], ?T("【查看手气】")}}
            ],
            notice:broadcast(guild, GPid, sys_guild, color:msg(?T("~ts发出的~ts已被抢完，手气最佳的是~ts，获得了~ts~ts。~ts"), FmtArgs));
        _ -> skip
    end,
    ok;
broadcast_recv(_Role, _RedPacket, _Id, _AssetsAtom, _RedName) ->
    ok.

%% @doc 更新红包数据
update_recv(Role = #role{id = RoleId, m_avatar = #m_avatar{used = AvatarBid}, face_id = FaceId, name = Name, guild_bag = #guild_bag{id = Gid, post = Post}}, Red = #g_mem_red_packet{val = Val, num = Num, list = [GetVal | List], mems = Mems}, Id, Now) ->
    Lock = {guild_mem_red_packet, Gid, Id},
    case lists:keymember(RoleId, 1, Mems) of
        false ->
            case sys_env:lock(Lock) of          % 加锁
                true ->
                    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                    M = {RoleId, Name, FaceId, AvatarBid, Post, GetVal, Now, FaceUpdateTime, FaceFile},
                    NewRed = Red#g_mem_red_packet{val = Val + GetVal, num = Num + 1, mems = [M | Mems], list = List},
                    ets:insert(guild_mem_red_packet, NewRed),  % 先更新ETs
                    sys_env:unlock(Lock), % 解锁
                    dets:insert(guild_mem_red_packet, NewRed), % 先解锁，再存盘
                    {ok, NewRed, GetVal};
                _ ->
                    sys_env:unlock(Lock), % 解锁
                    {false, ?T("抢红包失败,请重新尝试")}
            end;
        _ ->
            {false, ?T("不能重复领")}
    end.

%% @doc 领取公会红包
-spec apply_recv(#guild{}, tuple()) -> ok | {ok, #guild{}}.
apply_recv(Guild = #guild{members = Members}, {RoleId, RecvNum, Now}) ->
    case lists:keyfind(RoleId, #guild_member.id, Members) of
        M = #guild_member{} ->
            NewM = M#guild_member{red_packet_recv_num = RecvNum, red_packet_recv_time = Now},
            NewMembers = lists:keyreplace(RoleId, #guild_member.id, Members, NewM),
            NewGuild = Guild#guild{members = NewMembers},
            guild:sync_cache(NewGuild, false),
            {nosync, NewGuild};
        _ ->
            ok
    end.

%% @doc 领红包排行
-spec recv_rank(#role{}) -> list().
recv_rank(#role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_lib:elem(Gid, #guild.members) of
        {ok, Members} ->
            Members0 = [M || M <- Members, M#guild_member.red_packet_num > 0],
            Members1 = util:keys_sort([{asc, #guild_member.red_packet_time}, #guild_member.red_packet_price], Members0),
            [{Id, Name, Face, AvatarBid, Price, Num, FaceUpdateTime, FaceFile} || #guild_member{id = Id, face = Face, avatar_bid = AvatarBid, name = Name, red_packet_num = Num, red_packet_price = Price, face_update_time = FaceUpdateTime, face_file = FaceFile} <- Members1];
        _ ->
            []
    end.

%% @doc 红包列表
rand_red_packet(_Num, 0) ->
    [];
rand_red_packet(0, _Val) ->
    [];
rand_red_packet(1, Val) ->
    [Val];
rand_red_packet(Num, Val) ->
    BaseVal = max(1, util:floor(Val / Num * 0.3)), %% 最小值
    MaxVal = max(1, util:ceil(Val / Num * 1.7)),  %% 最大值
    RandVal = BaseVal * 4,       %% 每次随机发放值 理论上值越大各种偏差越大
    BaseList = [BaseVal || _I <- lists:seq(1, Num)],
    do_rand_red_packet(max(0, Val - BaseVal * Num), RandVal, MaxVal, BaseList, []).
do_rand_red_packet(0, _RandVal, _MaxVal, L1, L2) ->
    %% util:shuffle(L1 ++ L2);
    L1 ++ L2;
do_rand_red_packet(Val, RandVal, MaxVal, [], L2) ->
    do_rand_red_packet(Val, RandVal, MaxVal, L2, []);
do_rand_red_packet(Val, RandVal, MaxVal, [I | L1], L2) when I >= MaxVal -> %% 达到最大值，不再分配
    do_rand_red_packet(Val, RandVal, MaxVal, L1, [I | L2]);
do_rand_red_packet(Val, RandVal, MaxVal, [I | L1], L2) ->
    case util:rand(1, 100) of
        1 -> do_rand_red_packet(Val, RandVal, MaxVal, L1, [I | L2]);
        _ ->
            V1 = min(Val, util:rand(1, RandVal)),
            V2 = min(MaxVal - I, V1),
            do_rand_red_packet(Val - V2, RandVal, MaxVal, L1, [I + V2 | L2])
    end.
