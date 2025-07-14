%%----------------------------------------------------
%  好友信息处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(friend).
-export([
    init/0
    ,login/1
    ,logout/1
    ,save_info/1
    ,sync_status/2
    ,sync_info/2
    ,batch_req_add/2
    ,req_add/2
    ,apply_req_add/2
    ,apply_req_add_by_offline/2
    ,reply_add/3
    ,apply_reply_add/2
    ,apply_reply_add_by_offline/2
    ,apply_reply_add_check/2
    ,del/2
    ,apply_del/2
    ,batch_del/2
    ,add_intimacy/3
    ,search_list/1
    ,add_intimacy_list/3
    ,update_main_partner_used/3
    ,present/3
    ,apply_present/3
    ,batch_present/3
    , zero_push/1
    ,batch_add/2
    ,apply_present_status/3
    ,friend_num/1
]).
-include("common.hrl").
-include("role.hrl").
-include("friend.hrl").
-include("role_online.hrl").
-include("combat.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("game_assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("role_room.hrl").
-include("vip.hrl").

%% @doc 初始化好友信息
-spec init() -> #m_friend{}.
init() -> #m_friend{}.

%% @doc 登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{id = RoleId, m_friend = MFriend = #m_friend{is_open = ?true, list = []}}) ->
    case ets:lookup(friend_req_list, RoleId) of 
        [{RoleId, ReqList}] -> 
            ets:delete(friend_req_list, RoleId),
            put(friend_req_list, ReqList);
        _ -> pass 
    end,
    {ok, RF} = role_convert:do(role_friend, Role),
    friend_mgr:update_ets(role_friend, RF, all),
    L = friend_mgr:list_friends(RoleId),
    RoleT = ref_data(Role),
    {_, DrawCount} = var:get_var(RoleT, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    List = load_friend(L, RoleT, date:unixtime(), DrawCount, []),
    NRole = RoleT#role{m_friend = MFriend#m_friend{list = List}},
    NRole2 = push_present_info(NRole),
    friend_cross:online(NRole2, ?true),
    friend_lib:apply_friends(List, {?MODULE, sync_status, [{RoleId, ?true, RF#role_friend.login_time}]}),
    {ok, NRole2};
login(Role) ->
    NRole = push_present_info(Role),
    {ok, NRole}.
load_friend([], _Role, _Now, _RestDrawCount, L) ->
    L;
load_friend([F = #friend{fid = Fid} | T], Role = #role{m_room = #m_room{fanse_list = FanseList}}, Now, RestDrawCount, L) ->
    IsCross = case sys_lib:is_local(Fid) of
                  true->
                      ?false;
                  _->
                      ?true
              end,
    case friend_mgr:get_role_friend(Fid, IsCross) of
        {ok, RF} ->
            UsedCount = var:get_list_val(Role, day, ?var_day_friend_partner, Fid, 0),
            IsPresent = var:get_list_val(Role, day, ?var_day_friend_present, Fid, 0),
            IsFanse = lists:member(Fid, FanseList),
            FTmp = to_tmp(F, RF, IsCross, UsedCount, IsPresent, RestDrawCount, IsFanse),
            NewRestDrawCount = util:if_true(FTmp#friend_tmp.is_draw =:= 1, RestDrawCount - 1, RestDrawCount ),
            %% role_lib:cast(by_id, Fid, {?MODULE, sync_status, [{Role#role.id, ?true, Now}]}),
            load_friend(T, Role, Now, NewRestDrawCount, [FTmp | L]);
        _ ->
            load_friend(T, Role, Now, RestDrawCount, L)
    end.
to_tmp(#friend{fid = Fid, intimacy = Intimacy, ctime = Ctime, is_draw = Draw}, #role_friend{name = Name, dun_id = DunId, gname = Gname, gid = Gid, sex = Sex, career = Career, face_id = FaceId, lev = Lev, power = Power, login_time = LoginTime, login_out_time = LoginoutTime, is_online = IsOnLine, main_partner_id = MainPartnerId, partner_lev = PartnerLev, partner_bid = PartnerBid, partner_star = PartnerStar, is_home = IsHome, avatar_bid = AvatarBaseId, vip_lev = VipLev, soft = Soft, face_update_time = FaceUpdateTime, face_file = FaceFile}, IsCross, UsedCount, IsPresent, RestDrawCount, IsFanse) ->
    IsUsed = util:if_true(UsedCount =:= 0, 0, 1),
    IsDraw = util:if_true(RestDrawCount > 0, Draw, 0),
    #friend_tmp{fid = Fid, intimacy = Intimacy, dun_id = DunId, ctime = Ctime, name = Name, gname = Gname, gid = Gid, sex = Sex, career = Career, face_id = util:if_true(holiday_return_new:is_return(Fid) =:= ?true, FaceId * 10000, FaceId), lev = Lev, power = Power, login_time = LoginTime, login_out_time = LoginoutTime, is_online = IsOnLine, is_cross = IsCross, is_used = IsUsed, main_partner_id = MainPartnerId, partner_lev = PartnerLev, partner_bid = PartnerBid, partner_star = PartnerStar, is_present = IsPresent, is_draw = IsDraw, avatar_bid = AvatarBaseId, vip_lev = VipLev, is_fanse = IsFanse, is_home = IsHome, soft = Soft, face_update_time = FaceUpdateTime, face_file = FaceFile}.

ref_data(Role) ->
    Role1 = misc:five_data_to_zero(Role, ?var_day_five_friend_present_max, ?var_day_friend_present_max),
    Role2 = misc:five_data_to_zero(Role1, ?var_day_five_friend_partner, ?var_day_friend_partner),
    Role3 = misc:five_data_to_zero(Role2, ?var_day_five_friend_present, ?var_day_friend_present),
    Role3.

%% @doc 角色退出
-spec logout(#role{}) -> ok | {ok, #role{}}.
logout(Role = #role{id = Rid, m_friend = #m_friend{is_open = ?true, list = List}}) ->
    {ok, RF} = role_convert:do(role_friend, Role),
    NewRF = RF#role_friend{is_online = ?false, login_out_time = date:unixtime()},
    friend_cross:online(Role, ?false),
    friend_mgr:update_ets(role_friend, NewRF, all),
    friend_lib:apply_friends(List, {?MODULE, sync_status, [{Rid, ?false, NewRF#role_friend.login_time}]}),
    ok;
logout(_Role) ->
    ok.

%% @doc 保存角色好友信息
-spec save_info(#role{}) -> ok.
save_info(Role = #role{type = role, m_friend = #m_friend{is_open = ?true}}) ->
    {ok, RF} = role_convert:do(role_friend, Role),
%%     friend_lib:apply_friends(friend_lib:local_friends(Role), {?MODULE, sync_info, [RF]}),
    friend_lib:apply_friends(Role, {?MODULE, sync_info, [RF]}),

    CrossFriends = friend_lib:cross_friends(Role),
    Fun = fun({MainSrvId, _}) ->
            cluster_lib:cast(MainSrvId, friend_mgr, update_ets, [role_friend_cross, RF, all])
    end,
    cluster_lib:split_srv_exec(CrossFriends, #friend_tmp.fid, Fun),

    friend_mgr:update_ets(role_friend, RF, all);
save_info(_Role) -> ok.

%% @doc 同步好友在线信息
-spec sync_status(#role{}, tuple()) -> {ok, #role{}}.
sync_status(Role = #role{m_friend = MFriend = #m_friend{list = List}}, {Fid, IsOnline, Now}) ->
    NewList = case lists:keyfind(Fid, #friend_tmp.fid, List) of
         false -> List;
         F = #friend_tmp{} ->
            LoginoutTime = util:if_true(IsOnline == ?false, date:unixtime(), 0),
            NewF = F#friend_tmp{is_online = IsOnline, login_time = Now, login_out_time = LoginoutTime},
            ?DEBUG("好友在线状态:~w", [IsOnline]),
            sys_conn:pack_send(13301, {Fid, Now, IsOnline, LoginoutTime}),
            lists:keyreplace(Fid, #friend_tmp.fid, List, NewF)
    end,
    {ok, Role#role{m_friend = MFriend#m_friend{list = NewList}}}.

%% @doc 同步角色信息
-spec sync_info(#role{}, tuple()) -> {ok, #role{}}.
sync_info(Role = #role{m_friend = MFriend = #m_friend{list = List}}, #role_friend{dun_id = DunId, name = Name, gname = Gname, gid = Gid, sex = Sex, career = Career, face_id = FaceId, lev = Lev, power = Power, id = Fid, main_partner_id = MainPartnerId, partner_bid = PartnerBid, partner_lev = PartnerLev, partner_star = PartnerStar, is_home = IsHome, avatar_bid = AvatarBaseId, soft = Soft, face_update_time = FaceUpdateTime, face_file = FaceFile}) ->
    NewList = case lists:keyfind(Fid, #friend_tmp.fid, List) of
         false -> List;
         F = #friend_tmp{} ->
            NewF = F#friend_tmp{dun_id = DunId, name = Name, gname = Gname, gid = Gid, sex = Sex, career = Career, face_id = util:if_true(holiday_return_new:is_return(F#friend_tmp.fid) =:= ?true, FaceId * 10000, FaceId), lev = Lev, power = Power,
                main_partner_id = MainPartnerId, partner_bid = PartnerBid, partner_lev = PartnerLev, partner_star = PartnerStar, is_home = IsHome, avatar_bid = AvatarBaseId, soft = Soft, face_update_time = FaceUpdateTime, face_file = FaceFile},
            sys_conn:pack_send(13302, NewF),
            lists:keyreplace(Fid, #friend_tmp.fid, List, NewF)
    end,
    {ok, Role#role{m_friend = MFriend#m_friend{list = NewList}}}.

%% @doc 批量增加好友请求
-spec batch_req_add(#role{}, [role_id()]) -> {ok, #role{}}.
batch_req_add(Role, []) ->
    {ok, Role};
batch_req_add(Role, [Id | T]) ->
    case req_add(Role, Id) of 
        {ok, _Msg, NRole} ->
            batch_req_add(NRole, T);
        _ ->
            batch_req_add(Role, T) 
    end.

%% @doc 增加好友申请
-spec req_add(#role{}, role_id()) -> {false, bitstring()} | {ok, bitstring()} | {ok, bitstring(), #role{}}.
req_add(#role{id = Rid}, Rid) ->
    {false, ?T("不能增加自己为好友")};
req_add(#role{lev = Lev}, _Rid) when Lev < ?friend_min_lev ->
    {false, ?T("等级不足5级，无法添加好友")};
req_add(Role = #role{id = Rid, m_friend = MFriend = #m_friend{list = List, is_open = IsOpen}}, Fid) ->
    Num = length(List),
    Max = max_num(Role),
    case lists:keyfind(Fid, #friend_tmp.fid, List) of
        #friend_tmp{} ->
            {false, ?T("该玩家已是你的好友")};
        _ when Num >= Max ->
            {false, ?T("好友数量已达上限")};
        false ->
            case check_req_add_by_emulator(Role) of 
                {false, Reason} ->
                    {false, Reason};
                {true, Role1} ->
                    case friend_cross:check_cross(Role1, Fid) of
                        {false, Reason} ->
                            {false, Reason};
                        _ ->
                            case sns_black:is_black(Rid, Fid) of
                                true ->
                                    %% 添加处理:对方加自己进黑名单 不发送添加请求
                                    {ok, ?T("不可添加黑名单对象为好友")};
                                false ->
                                    {ok, FReq} = role_convert:do(friend_req, Role1),
                                    case catch role_lib:call(by_id, Fid, {?MODULE, apply_req_add, [FReq]}) of
                                        ok when IsOpen =:= ?true ->
                                            {ok, ?T("请求已发放，请耐心等待")};
                                        ok ->
                                            {ok, RF} = role_convert:do(role_friend, Role1),
                                            friend_mgr:update_ets(role_friend, RF, all),
                                            {ok, ?T("请求已发放，请耐心等待"), Role1#role{m_friend = MFriend#m_friend{is_open = ?true}}};
                                        {error, not_found} -> %% 对方不在线
                                            case catch cluster_lib:call(element(2, Fid), ?MODULE, apply_req_add_by_offline, [Fid, FReq]) of
                                                ok when IsOpen =:= ?true ->
                                                    {ok, ?T("请求已发放，请耐心等待")};
                                                ok ->
                                                    {ok, RF} = role_convert:do(role_friend, Role1),
                                                    friend_mgr:update_ets(role_friend, RF, all),
                                                    {ok, ?T("请求已发放，请耐心等待"), Role1#role{m_friend = MFriend#m_friend{is_open = ?true}}};
                                                {false, Reason} ->
                                                    {false, Reason};
                                                _ ->
                                                    {false, ?T("对方不在线")}
                                            end;
                                        {false, Reason} ->
                                            {false, Reason};
                                        _ ->
                                            {false, ?T("对方不在线")}
                                    end
                            end
                    end
            end
    end.
apply_req_add(#role{lev = Lev}, _) when Lev < ?friend_min_lev ->
    {ok, {false, ?T("对方等级不足")}};
apply_req_add(Role = #role{id = Rid, name = Name, m_friend = #m_friend{list = List}}, FReq = #friend_req{id = Fid}) ->
    Max = max_num(Role),
    Num = length(List),
    ReqList = util:get(friend_req_list, []),
    Now = date:unixtime(),
    case lists:keyfind(Fid, #friend_req.id, ReqList) of
        false when Num >= Max ->
            {ok, {false, ?T("对方好友人数已达上限")}};
        #friend_req{time = T} when Now - T < 60 ->
            {ok, {false, ?T("已经发送过请求，请耐心等待")}};
        _ ->
            case sns_black:is_black(Rid, Fid) of
                true ->
                    {ok, {false, ?T("对方把你列入了黑名单")}};
                _ ->
                    case friend_cross:check_cross(Role, Fid) of
                        {false, Reason} ->
                            {ok, {false, util:fbin("[~s]~s", [Name, Reason])}};
                        _ ->
                            NewFReq = FReq#friend_req{time = date:unixtime()},
                            put(friend_req_list, [NewFReq | lists:keydelete(Fid, #friend_req.id, ReqList)]),
                            %% 屏幕下方提示
                            notice_below:send(add_friend),
                            sys_conn:pack_send(13304, NewFReq),
                            {ok, ok}
                    end
            end
    end.

%% @doc 模拟器增加好友限制
check_req_add_by_emulator(Role = #role{lev = Lev, m_vip = #m_vip{lev = 0}}) when Lev < 50 ->
    case get(emulator) of 
        <<"true">> -> %% 模拟器 每天限制次数增加好友申请
            case var:get_var(Role, day, ?var_day_req_add_friend_by_emulator, 0) of
                0 ->
                    {true, var:set_var(Role, day, ?var_day_req_add_friend_by_emulator, 1)};
                _ ->
                    {false, <<>>}
            end;
        _ ->
            {true, Role}
    end;
check_req_add_by_emulator(Role) -> {true, Role}.

%% @doc 离线请求增加好友
apply_req_add_by_offline(RoleId, FReq = #friend_req{id = Fid}) ->
    IsCross = 
    case sys_lib:is_local(Fid) of
        true-> ?false;
        _-> ?true
    end,
    case friend_mgr:get_role_friend(RoleId, ?false) of
        {ok, #role_friend{lev = Lev}} when IsCross =:= ?true andalso Lev =< ?friend_cross_min_lev ->
            {false, ?T("对方等级不足，不能增加跨服好友")};
        {ok, _} ->
            case length(friend_mgr:list_friends(RoleId)) >= ?friend_num_max of 
                true ->
                    {false, ?T("对方好友数量达到上限")};
                false ->
                    case sns_black:is_black(RoleId, Fid) of
                        true ->
                            {false, ?T("对方把你列入了黑名单")};
                        _ ->
                            ReqList = 
                            case ets:lookup(friend_req_list, RoleId) of 
                                [{_, L1}] -> L1;
                                _ -> []
                            end,
                            case lists:keyfind(Fid, #friend_req.id, ReqList) of
                                #friend_req{} ->
                                    {false, ?T("已经发送过请求，请耐心等待")};
                                _ ->
                                    ets:insert(friend_req_list, {RoleId, [FReq | ReqList]}),
                                    ok 
                            end
                    end
            end;
        _ ->
            {false, ?T("查找不到对方好友信息数据")}
    end.

%% 一键同意好友申请
batch_add(Role, Ids) ->
    do_batch_add(Role, Ids, []).
do_batch_add(Role, [], DelIds) ->
    {ok, Role, DelIds};
do_batch_add(Role, [Id | T], DelIds) ->
    case reply_add(Role, Id, ?true) of
        {ok, NRole} -> do_batch_add(NRole, T, [Id | DelIds]);
        _ -> do_batch_add(Role, T, DelIds)
    end.

%% @doc B回复A好友请求
-spec reply_add(#role{}, role_id(), 0|1) -> {false, bitstring()} | {ok, #role{}}.
reply_add(#role{id = Rid}, Rid, _Agree) ->
    {false, ?T("不能处理自己的请求")};
reply_add(Role = #role{id = RoleId, m_friend = #m_friend{list = List}}, Fid, ?true) ->
    case lists:keyfind(Fid, #friend_req.id, util:get(friend_req_list, [])) of
        #friend_req{} ->
            put(friend_req_list, lists:keydelete(Fid, #friend_req.id, util:get(friend_req_list, []))),
            Max = max_num(Role),
            Num = length(List),
            case lists:keyfind(Fid, #friend_tmp.fid, List) of
                false when Num >= Max ->
                    {false, ?T("好友数量已达上限")};
                false ->
                    case sns_black:is_black(RoleId, Fid) of
                        true ->
                            {false, ?T("对方被你列入了黑名单")};
                        _ ->
                            {ok, RF} = role_convert:do(role_friend, Role),
                            IsCross = case sys_lib:is_local(Fid) of
                                true->
                                    ?false;
                                _->?true
                            end,
                            case catch role_lib:call(by_id, Fid, {?MODULE, apply_reply_add, [{RF, self(),IsCross}]}) of
                                {ok, TarRF} ->
                                    NRole = add_new(Role, TarRF, IsCross),
                                    {ok, NRole};
                                {false, Reason} ->
                                    {false, Reason};
                                {error, not_found} ->
                                    case catch cluster_lib:call(element(2, Fid), ?MODULE, apply_reply_add_by_offline, [Fid, {RF, self(), IsCross}]) of
                                        {ok, TarRF} ->
                                            NRole = add_new(Role, TarRF, IsCross),
                                            {ok, NRole};
                                        {false, Reason} ->
                                            {false, Reason};
                                        _ ->
                                            {false, ?T("对方不在线，获取不到对方数据信息")}
                                    end;
                                _ ->
                                    {false, ?T("对方不在线")}
                            end 
                    end;
                _ ->
                    {false, ?T("对方已经是你的好友了")}
            end;
        _ ->
            {false, ?T("增加好友失败")}
    end;
reply_add(#role{name = Name}, Fid, _Agree) ->
    put(friend_req_list, lists:keydelete(Fid, #friend_req.id, util:get(friend_req_list, []))),
    notice:alert(Fid, util:fbin(?T("~ts拒绝了你的加好友申请"), [Name])),
    ok.

apply_reply_add(Role = #role{id = RoleId, m_friend = #m_friend{list = List}}, {TarRF = #role_friend{id = Fid}, TarPid,IsCross}) ->
    Max = max_num(Role),
    Num = length(List),
    case Num >= Max of
        true ->
            {ok, {false, ?T("对方好友数量已满")}};
        _ ->
            case sns_black:is_black(RoleId, Fid) of
                true ->
                    {ok, {false, ?T("对方把你列入了黑名单")}};
                _ ->
                    {ok, RF} = role_convert:do(role_friend, Role),
                    NRole = add_new(Role, TarRF, IsCross),
                    role:apply(async, TarPid, {?MODULE, apply_reply_add_check, [{RF, IsCross}]}),
                    {ok, {ok, RF}, NRole}
            end
    end.

%% 离线增加好友
apply_reply_add_by_offline(RoleId, {TarRF = #role_friend{id = Fid}, TarPid, IsCross}) ->
    case friend_mgr:get_role_friend(RoleId, ?false) of
        {ok, #role_friend{lev = Lev}} when IsCross =:= ?true andalso Lev =< ?friend_cross_min_lev ->
            {false, ?T("对方等级不足，不能增加跨服好友")};
        {ok, RF} ->
            case length(friend_mgr:list_friends(RoleId)) >= ?friend_num_max of 
                true ->
                    {false, ?T("对方好友数量达到上限")};
                false ->
                    case sns_black:is_black(RoleId, Fid) of
                        true ->
                            {false, ?T("对方把你列入了黑名单")};
                        _ ->
                            Tab = 
                            case IsCross of
                                ?true -> role_friend_cross;
                                _-> role_friend
                            end,
                            F = #friend{myid = RoleId, fid = Fid, ctime = date:unixtime()},
                            friend_mgr:update_ets(friends, F, all),
                            friend_mgr:update_ets(Tab, TarRF, all),
                            role:apply(async, TarPid, {?MODULE, apply_reply_add_check, [{RF, IsCross}]}),
                            {ok, RF}
                    end
            end;
        _ ->
            {false, ?T("对方不在线，获取不到对方角色数据信息")}
    end.

apply_reply_add_check(Role = #role{m_friend = #m_friend{list = List}}, {TarRF, IsCross}) ->
    case lists:keyfind(TarRF#role_friend.id, #friend_tmp.fid, List) of
        false -> %% 同步时未增加成功 再增加下
            NRole = add_new(Role, TarRF, IsCross),
            {ok, NRole};
        _ ->
            ok
    end.

add_new(Role = #role{id = RoleId, m_friend = MFriend = #m_friend{list = List}, m_room = #m_room{fanse_list = FanseList}}, TarRF = #role_friend{id = Fid = {FSid, _}, name = FName, login_time = Time}, IsCross) ->
    F = #friend{myid = RoleId, fid = Fid, ctime = Time},
    UsedCount = var:get_list_val(Role, day, ?var_day_friend_partner, Fid, 0),
    IsPresent = var:get_list_val(Role, day, ?var_day_friend_present, Fid, 0),
    IsFanse = lists:member(Fid, FanseList),
    FTmp = to_tmp(F, TarRF, IsCross, UsedCount, IsPresent, 0, IsFanse),
%%     Tab = util:is_true(IsCross, role_friend_cross, role_friend),
    Tab = case IsCross of
              ?true->
                  role_friend_cross;
              _->
                  role_friend
          end,
    friend_mgr:update_ets(friends, F, all),
    friend_mgr:update_ets(Tab, TarRF, all),
    sys_conn:pack_send(13310, FTmp),
    FrdRole = Role#role{m_friend = MFriend#m_friend{is_open = ?true, list = [FTmp | List]}},
    Evts = case IsCross of
               ?true->
                   [#evt_add_friend{}, #evt_friend{}, #evt_friend_cluster{}, #r_evt_friend_add{cache = #{friend_name => FName}},
                       #r_evt_friend_cluster_add{cache = #{friend_name => FName, service_name => util:fbin(?T("S_~w"), [FSid])}}];
               _->
                   [#evt_add_friend{}, #evt_friend{}, #evt_friend_cluster{}, #r_evt_friend_add{cache = #{friend_name => FName}}]
           end,
    role_trigger:fire(Evts, FrdRole).

%% 更新好友伙伴的使用情况
-spec update_main_partner_used(#role{}, role_id(), 0 | 1) -> #role{}.
update_main_partner_used(Role = #role{m_friend = MFriend = #m_friend{list = List}}, Fid, IsUsed ) ->
    case lists:keyfind(Fid, #friend_tmp.fid, List) of
        FTmp = #friend_tmp{is_used = OldIsUsed} when OldIsUsed =/= IsUsed ->
            NewList = lists:keyreplace(Fid, #friend_tmp.fid, List, FTmp#friend_tmp{is_used = IsUsed}),
            sys_conn:pack_send(13302, FTmp#friend_tmp{is_used = IsUsed}),
            Role#role{m_friend = MFriend#m_friend{list = NewList}};
        _ -> Role
    end.

%% @doc 删除好友处理
-spec del(#role{}, role_id()) -> {false, bitstring()} | {ok, #role{}}.
del(Role = #role{id = RoleId, m_friend = MFriend = #m_friend{list = List}}, Fid = {_, FSrvId}) ->
    case lists:keyfind(Fid, #friend_tmp.fid, List) of
        false ->
            {false, ?T("没有该好友，删除失败")};
        _ ->
            friend_mgr:del_friend(RoleId, Fid),
            say_private:do_del_private_offine_msg(RoleId, Fid),
            say_private:do_del_private_offine_msg(Fid, RoleId),
            NRole = Role#role{m_friend = MFriend#m_friend{list = lists:keydelete(Fid, #friend_tmp.fid, List)}},
            NewRole = role_trigger:fire([#evt_friend{}, #evt_friend_cluster{}], NRole),
            cluster_lib:cast(FSrvId, ?MODULE, apply_del, [Fid, RoleId]),
            {ok, NewRole}
    end.
apply_del(RoleId = {_, _}, Fid) ->
    friend_mgr:del_friend(RoleId, Fid),
    role_lib:cast(by_id, RoleId, {?MODULE, apply_del, [Fid]});
apply_del(Role = #role{id = RoleId, m_friend = MFriend = #m_friend{list = List}}, Fid) ->
    case lists:keyfind(Fid, #friend_tmp.fid, List) of
        false ->
            ok;
        _ ->
            friend_mgr:del_friend(Fid, RoleId),
            NRole = Role#role{m_friend = MFriend#m_friend{list = lists:keydelete(Fid, #friend_tmp.fid, List)}},
            NewRole = role_trigger:fire([#evt_friend{}, #evt_friend_cluster{}], NRole),
            sys_conn:pack_send(13308, Fid),
            {ok, NewRole}
    end.

%% @doc 批量删除好友
-spec batch_del(#role{}, [role_id()]) -> {ok, #role{}, [role_id()]}.
batch_del(Role, Ids) ->
    do_batch_del(Role, Ids, []).
do_batch_del(Role, [], DelIds) ->
    {ok, Role, DelIds};
do_batch_del(Role, [Id | T], DelIds) ->
    case del(Role, Id) of
        {ok, NRole} -> do_batch_del(NRole, T, [Id | DelIds]);
        _ -> do_batch_del(Role, T, DelIds)
    end.

%% @doc 好友赠送体力
-spec present(#role{}, role_id(), pos_integer()) -> {false, bitstring()} | {ok, #role{}, pos_integer(), pos_integer()}.
present(Role = #role{m_friend = #m_friend{list = List}}, Fid, Type) ->
    case lists:keyfind(Fid, #friend_tmp.fid, List) of
        FTmp = #friend_tmp{} ->
            present2(Role, Fid, Type, FTmp);
        _ ->
            {false, ?T("该玩家不是你的好友")}
    end.
present2(Role = #role{name = RoleName, id = Id, m_friend = MFriend = #m_friend{list = List}}, Fid, ?friend_present, FTmp = #friend_tmp{name = Name, is_draw = Draw}) ->
    IsPresent = var:get_list_val(Role, day, ?var_day_friend_present, Fid, 0), %% {0/1,0/1/2}
    {PresentCount, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    if
        IsPresent == 1 ->
            {false, ?T("已赠送友情点")};
        PresentCount =< 0 ->
            {false, ?T("今天赠送友情点已达到上限")};
        true ->
            NewList = lists:keyreplace(Fid, #friend_tmp.fid, List, FTmp#friend_tmp{is_present = 1}),
%%             L = friend_mgr:list_friends(Fid),
%%             case lists:keyfind(Id, #friend.fid, L) of
%%                 F = #friend{} ->
%%                     friend_mgr:update_friend(F#friend{is_draw = 1});
%%                 _ ->
%%                     cluster_lib:cast(FSrvId, ?MO, update_friend, [F#friend{is_draw = 1}])
%%             end,
%%             GL =
%%                 case calc_present_times(?friend_present, PresentCount) < 5 of
%%                     true ->
%%                         format:val_to_gain([{?assets_friend_point, ?friend_present_val},{?assets_coin, ?friend_present_coin_val}], friend_present);
%%                     _ ->
%%                         format:val_to_gain([{?assets_coin, ?friend_present_coin_val}], friend_present)
%%                 end,
            GL = format:val_to_gain([{?assets_coin, ?friend_present_coin_val}], friend_present),
            case role_gain:do(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, GRole} ->
                    role_lib:cast(by_id, Fid, {?MODULE, apply_present, [Id, RoleName]}),
                    apply_present_status(Fid, Id),
                    notice:alert(GRole, util:fbin(?T("成功赠送~ts礼物,~ts"), [Name,format:gain_text(GL, GRole)])),
                    Role1 = var:set_list_val(GRole, day, ?var_day_friend_present, Fid, 1),
                    VarRole = var:set_var(Role1, day, ?var_day_friend_present_max, {PresentCount - 1, DrawCount}),
                    NRole = VarRole#role{m_friend = MFriend#m_friend{list = NewList}},
                    NRole1 = role_weekly:fire(NRole, {add_send_point, 1}),
                    {ok, NRole2} = holiday_lucky_dog_lib:fire(NRole1, evt_friend_present, 0),
                    NewRole = role_trigger:fire(#evt_friend_present{base_id = ?assets_friend_point, val = ?friend_present_val}, NRole2),
                    log:log_gain(GL, Role, NewRole, ?log_friend, util:fbin("赠送好友友情点:~w", [Fid])),
                    {ok, NewRole, 1, Draw}
            end
    end;
present2(Role = #role{id = RoleId, m_friend = MFriend = #m_friend{list = List}}, Fid, ?friend_draw, FTmp = #friend_tmp{name = _Name, is_draw = IsDraw}) ->
    {PresentCount, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    if
        DrawCount =< 0 ->
            {false, ?T("今天领取友情点已达到上限")};
        IsDraw =/= 1 ->
            {false, ?T("没有可领取的友情点")};
        true ->
            Times = calc_present_times(?friend_draw, DrawCount),
            GL =
                case Times < ?friend_draw_limit of
                    true ->
                        format:val_to_gain([{?assets_friend_point, ?friend_present_val},{?assets_coin, ?friend_present_coin_val}], friend_present);
                    _ ->
                        format:val_to_gain([{?assets_coin, ?friend_present_coin_val}], friend_present)
                end,
            case role_gain:do(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    log:log_gain(GL, Role, Role1, ?log_friend, util:fbin("领取好友赠送友情点:~w", [Fid])),
                    L = friend_mgr:list_friends(RoleId),
                    case lists:keyfind(Fid, #friend.fid, L) of
                        F = #friend{} ->
                            friend_mgr:update_friend(F#friend{is_draw = 0});
                        _ ->
                            skip
                    end,
                    notice:alert(Role1, util:fbin(?T("成功领取好友礼物,~ts"), [format:gain_text(GL, Role1)])),
                    NRole = var:set_var(Role1, day, ?var_day_friend_present_max, {PresentCount, DrawCount - 1}),
                    NewRole = role_trigger:fire(#evt_get_friend_point{count = ?friend_present_val}, NRole),
                    NewList = lists:keyreplace(Fid, #friend_tmp.fid, List, FTmp#friend_tmp{is_draw = 0}),
                    IsPresent = var:get_list_val(Role, day, ?var_day_friend_present, Fid, 0),
                    {ok, NewRole#role{m_friend = MFriend#m_friend{list = NewList}}, IsPresent, 0}
            end
    end;
present2(_Role, _Fid, _Type, _FTmp) ->
    {false, ?T("参数错误")}.
apply_present_status(Fid, Id) ->
    L = friend_mgr:list_friends(Fid),
    case lists:keyfind(Id, #friend.fid, L) of
        F = #friend{} ->
            friend_mgr:update_friend(F#friend{is_draw = 1});
        _ ->
            ok
    end,
    ok.
%% 废弃,会对离线角色无效
apply_present_status(Role, Fid, Id) ->
    L = friend_mgr:list_friends(Fid),
    case lists:keyfind(Id, #friend.fid, L) of
        F = #friend{} ->
            friend_mgr:update_friend(F#friend{is_draw = 1});
        _ ->
            ok
    end,
    {ok, Role}.
apply_present(Role = #role{m_friend = MFriend = #m_friend{list = List}, id = RoleId}, Fid, FRoleName) ->
    {_, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    NotDrawCount = length([ 1 || #friend_tmp{is_draw = 1} <- List]),
    case lists:keyfind(Fid, #friend_tmp.fid, List) of
        FTmp = #friend_tmp{is_draw = Draw} when Draw =/= 1 ->
            NewList =
            case (DrawCount - NotDrawCount) > 0 of
                true ->
                    sys_conn:pack_send(13302, FTmp#friend_tmp{is_draw = 1}),
                    notice_below:send(RoleId, give),
                    notice:alert(Role, util:fbin(?T("~ts向你赠送了一份礼物哦"), [color:format({name, Fid, FRoleName})])),
                    lists:keyreplace(Fid, #friend_tmp.fid, List, FTmp#friend_tmp{is_draw = 1});
                _ ->
                    List
            end,
            {ok, Role#role{m_friend = MFriend#m_friend{list = NewList}}};
        _ -> {ok, Role}
    end.
%% @doc 一键赠送体力
batch_present(Role, [], ?friend_draw) ->
    {false, ?T("已经领取所有礼物"), [], Role};
batch_present(Role, [], ?friend_present) ->
    {PresentCount, _} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    case PresentCount =< 0 of
        true ->
            {false, ?T("今天赠送友情点已达到上限"), [], Role};
        _ ->
            {false, ?T("没有可赠送的好友"), [], Role}
    end;
batch_present(Role, Ids, Type) ->
    batch_present2(Role, Ids, Type, [], ok, <<>>).
batch_present2(Role = #role{m_friend = #m_friend{list = List}}, [], _Type, L, Flag, Reason) ->
    {PresentCount, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    role:pack_send(Role, 13300, {PresentCount, DrawCount, ?friend_draw_count, List}),
    {Flag, Reason, L, Role};
batch_present2(Role, [{Rid, SrvId}|Ids], Type, L, Flag, Reason) ->
    case friend:present(Role, {Rid, SrvId}, Type) of
        {ok, NRole, Present, Draw} ->
            batch_present2(NRole, Ids, Type, [{Rid, SrvId, Present, Draw}|L], Flag, Reason);
        {false, Msg} ->
            batch_present2(Role, Ids, Type, L, false, Msg)
    end.

%% @doc 5点重置好友变量
zero_push(Role =  #role{m_friend = MFriend = #m_friend{list = List}}) ->
    Fun = fun(FTmp, Acc) ->
                [FTmp#friend_tmp{is_present = 0, is_used = 0}|Acc]
          end,
    NList = lists:foldl(Fun, [], List),
    role:redirect(Role, 13300, {}),
    {ok, Role#role{m_friend = MFriend#m_friend{list = NList}}}.

%% @doc 和战斗好友的亲密度增加
-spec add_intimacy_list(#role{}, #combat{}, pos_integer()) -> #role{}.
add_intimacy_list(Role, _Combat, _CombatResult) ->
    Role.
%% @doc 和指定好友的亲密度增加
-spec add_intimacy(#role{}, role_id(), pos_integer()) -> {ok, #role{}}.
add_intimacy(Role, _Fid, _AddVal) ->
    {ok, Role}.

%% @doc 获取好友数量上限
-spec max_num(#role{}) -> pos_integer().
max_num(_Role) -> ?friend_num_max.

%% @doc 查找好友推存列表
-spec search_list(#role{}) -> [#role_online{}].
search_list(Role) ->
    L = role_lib:get_online_role(),
    L1 = filter_search_list(L, Role, []),
    N = 5,
    case length(L1) > N of
        true -> list_util:rand_more(L1, N);
        _ -> L1
    end.
filter_search_list([], _Role, L) ->
    L;
filter_search_list([#role_online{id = Rid} | T], Role = #role{id = Rid}, L) ->
    filter_search_list(T, Role, L);
filter_search_list([#role_online{lev = Lev} | T], Role, L) when Lev < ?friend_min_lev ->
    filter_search_list(T, Role, L);
filter_search_list([#role_online{lev = Lev1} | T], Role = #role{lev = Lev}, L) when abs(Lev-Lev1) > 30 ->
    filter_search_list(T, Role, L);
filter_search_list([R | T], Role, L) ->
    case sns_black:is_black(Role#role.id, R#role_online.id) of
        true ->
            filter_search_list(T, Role, L);
        _ ->
            case friend_lib:is_friend(Role, R#role_online.id) of
                true -> filter_search_list(T, Role, L);
                _ -> filter_search_list(T, Role, [R | L])
            end
    end.

calc_present_times(?friend_draw, Time) when is_integer(Time) ->
    ?friend_draw_count - Time;
calc_present_times(?friend_present, Time) when is_integer(Time) ->
    ?friend_present_count - Time;
calc_present_times(_, _Time) ->
    0.

push_present_info(Role = #role{m_friend = MFriend = #m_friend{list = List}, id = RoleId}) ->
    L = friend_mgr:list_friends(RoleId),
    {_, DrawCount} = var:get_var(Role, day, ?var_day_friend_present_max, {?friend_present_count, ?friend_draw_count}),
    NotDrawCount = length([ 1 || #friend_tmp{is_draw = 1} <- List]),
    Fun = fun(Friend, {Count, Acc}) ->
        case Friend of
            #friend{fid = Fid, is_draw = 1} ->
                case lists:keyfind(Fid, #friend_tmp.fid, Acc) of
                    FTmp = #friend_tmp{is_draw = Draw} when Draw =/= 1 ->
                        NewList =
                        case Count > 0 of
                            true ->
                                role:pack_send(RoleId, 13302, FTmp#friend_tmp{is_draw = 1}),
                                notice_below:send(RoleId, give),
                                lists:keyreplace(Fid, #friend_tmp.fid, Acc, FTmp#friend_tmp{is_draw = 1});
                            _ ->
                                List
                        end,
                        {Count-1 ,NewList};
                    _ ->
                        {Count ,Acc}
                end;
            _ ->
                {Count, Acc}
        end
    end,
    {_, NewTmpL} = lists:foldl(Fun, {(DrawCount - NotDrawCount), List}, L),
    NewMFriend = MFriend#m_friend{list = NewTmpL},
    NRole = Role#role{m_friend = NewMFriend},
    NRole.

%% @doc 好友数量
-spec friend_num(#role{}) -> integer().
friend_num(#role{m_friend = #m_friend{list = List}}) ->
    length(List).
