%%----------------------------------------------------
%% 邀请码处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(invite_code_return).
-export([
    gm/2
    ,login/1
    ,logout/1
    ,sync_info/1
    ,apply_sync_info/2
    ,apply_sync_bind_info/2
    ,apply_add_bind_role/2
    ,bind_code/2
    ,apply_bind_role/1
    ,apply_bind_fail/2
    ,push_reward/1
    ,get_reward/2
    ,get_bind_role/2
]).
-include("common.hrl").
-include("role.hrl").
-include("invite_code.hrl").
-include("role_misc.hrl").
-include("vip.hrl").
-include("avatar.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("holiday_return.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc gm命令处理
-spec gm(#role{}, tuple()) -> ok | {ok, #role{}}.
gm(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{reward_list = RewardList}}, {set_num, Id, Num}) ->
    NewRewardList =
    case lists:keyfind(Id, 1, RewardList) of
        false ->
            [{Id, Num, 0} | RewardList];
        {Id, _N, Had} ->
            lists:keyreplace(Id, 1, RewardList, {Id, Num, Had})
    end,
    NRole = Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{reward_list = NewRewardList}},
    push_reward(NRole),
    {ok, NRole};
gm(_Role, _) ->
    ok.

%% @doc 登录绑定处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{id = RoleId, misc = Misc}) ->
    case ets:lookup(invite_code_role, RoleId) of
        [#invite_code_role{return_list = List}] ->
            RList = load_data(List, []),
            {_, NRole} = calc_reward(Role#role{misc = Misc#role_misc{return_code_list = RList}}),
            {ok, NRole};
        _ ->
            ok
    end.
load_data([], L) ->
    L;
load_data([RoleId | T], L) ->
    case ets:lookup(invite_code_return_bind, RoleId) of
        [R] -> load_data(T, [R#invite_code_bind{is_return = ?true} | L]);
        _ -> load_data(T, L)
    end.

%% @doc 退出登录处理
-spec logout(#role{}) -> ok | {ok, #role{}}.
logout(Role) ->
    sync_info(Role, ?false),
    ok.

%% @doc 同步绑定信息
-spec sync_info(#role{}, 0..1) -> ok.
sync_info(Role) ->
    sync_info(Role, ?true).
sync_info(#role{id = RoleId, max_power = MaxPower, m_holiday_return = #m_holiday_return{bind_code = Code, bind_charge = ReturnCharge, bind_power = BindPower}, misc = #role_misc{return_code_list = InviteCodeList}, sex = Sex, lev = Lev, name = Name, m_avatar = #m_avatar{used = AvatarBid}, m_vip = #m_vip{lev = VipLev}, power = Power,
    face_id = FaceId, reg_idfa = RegIdfa, reg_ip = RegIp}, Online) when Code > 0 orelse InviteCodeList =/= [] ->
    case ets:lookup(invite_code_return_bind, RoleId) of
        [R = #invite_code_bind{code = Code, bind_id = BindId = {_, BindSrvId}}] ->
            ReturnPower = util:if_true(Code == 0, 0, max(0, MaxPower - BindPower)),
            NewR = R#invite_code_bind{name = Name, sex = Sex, vip = VipLev, lev = Lev, face = FaceId, power = Power, avatar_bid = AvatarBid, login_time = date:unixtime(), online = Online, reg_idfa = RegIdfa, reg_ip = RegIp, return_charge = ReturnCharge, return_power = ReturnPower},
            d_ets_lib:save_ets(invite_code_return_bind, NewR),
            case Code > 0 of
                true ->
                    cluster_lib:cast(BindSrvId, ?MODULE, apply_sync_bind_info, [NewR, BindId]);
                _ -> pass
            end,
            Fun = fun({MainSrvId, L1}) ->
                           L2 = [Rid || #invite_code_bind{role_id = Rid} <- L1],
                           cluster_lib:cast(MainSrvId, ?MODULE, apply_sync_bind_info, [NewR, L2])
                   end,
            cluster_lib:split_srv_exec(InviteCodeList, #invite_code_bind.role_id, Fun),
            ok;
        _ ->
            ok
    end;
sync_info(_Role, _Online) ->
    ok.

%% @doc 异步更新绑定信息
-spec apply_sync_info(#role{}, #invite_code_bind{}) -> {ok, #role{}}.
apply_sync_info(Role = #role{misc = Misc = #role_misc{return_code_list = List}}, BindRole = #invite_code_bind{role_id = TarRoleId}) ->
    d_ets_lib:save_ets(invite_code_return_bind, BindRole),
    NewList = lists:keyreplace(TarRoleId, #invite_code_bind.role_id, List, BindRole),
    Role1 = Role#role{misc = Misc#role_misc{return_code_list = NewList}},
    sys_conn:pack_send(19803, {BindRole}),
    case calc_reward(Role1) of
        {true, NRole} ->
            push_reward(NRole),
            {ok, NRole};
        _ ->
            {ok, Role1}
    end;
apply_sync_info(_Role, _BindRole) ->
    ok.

%% @doc 同步绑定信息
-spec apply_sync_bind_info(#invite_code_bind{}, [role_id()]) -> ok.
apply_sync_bind_info(BindRole = #invite_code_bind{}, BindId = {_, _}) ->
    d_ets_lib:save_ets(invite_code_return_bind, BindRole),
    role_lib:cast(by_id, BindId, {?MODULE, apply_sync_info, [BindRole]}),
    ok;
apply_sync_bind_info(BindRole = #invite_code_bind{}, _RoleIds) ->
    d_ets_lib:save_ets(invite_code_return_bind, BindRole),
    ok;
apply_sync_bind_info(_, _) ->
    ok.

%% @doc 增加绑定角色
-spec apply_add_bind_role(#role{}, #invite_code_bind{}) -> ok | {ok, #role{}}.
apply_add_bind_role(Role = #role{misc = Misc = #role_misc{return_code_list = List}}, BindRole = #invite_code_bind{role_id = TarRoleId}) ->
    NewList = lists:keystore(TarRoleId, #invite_code_bind.role_id, List, BindRole),
    NRole = Role#role{misc = Misc#role_misc{return_code_list = NewList}},
    sys_conn:pack_send(19803, {BindRole}),
    {ok, NRole}.

%% @doc 绑定邀请码
-spec bind_code(#role{}, Code::pos_integer()) -> {ok, #role{}} | {false, binary()} | {false, pos_integer(), binary()}.
bind_code(#role{m_holiday_return = #m_holiday_return{bind_code = BindCode}}, _Code) when BindCode > 0 ->
    {false, ?true, ?T("已绑定邀请，无需再次绑定")};
bind_code(Role = #role{account = Account, id = RoleId, m_holiday_return = MHolidayReturn = #m_holiday_return{bind_end_time = BindEndTime}, max_power = MaxPower}, Code) ->
    Now = date:unixtime(),
    case BindEndTime =/= 0 andalso BindEndTime > Now of
        true ->
            case ets:lookup(invite_code_return_bind, RoleId) of
                [#invite_code_bind{code = Code1}] when Code1 > 0 ->
                    {false, ?true, ?T("已绑定邀请，无法再次绑定")};
                _ ->
                    case big_world_lib:call(all_big_world, c_invite_code_mgr, lookup, [Code]) of
                        false ->
                            {false, ?T("邀请码不存在")};
                        {ok, {Code, RoleId, _Account, _Time}} ->
                            {false, ?T("不能使用自己的邀请码")};
                        {ok, {Code, _RoleId, Account, _Time}} ->
                            {false, ?T("不能使用自己的邀请码")};
                        {ok, {Code, TarRoleId, _Account, _Time}} ->
                            case check_server_id(RoleId, TarRoleId) of
                                true ->
                                    {ok, BindRole0} = role_convert:do(invite_code_bind, Role),
                                    BindRole = BindRole0#invite_code_bind{bind_id = TarRoleId, code = Code, is_return = ?true},
                                    case big_world_lib:call(element(2, TarRoleId), ?MODULE, apply_bind_role, [BindRole]) of
                                        ok ->
                                            d_ets_lib:save_d_ets(invite_code_return_bind, BindRole),
                                            {ok, Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{bind_code = Code, bind_roleid = TarRoleId, bind_power = MaxPower}}};
                                        {false, Reason} ->
                                            {false, Reason};
                                        _Err ->
                                            ?ERR("大世界请求邀请码信息时失败:~w", [_Err]),
                                            {false, ?T("系统繁忙中，请稍后尝试")}
                                    end;
                                _ ->
                                    {flase, ?T("不同平台邀请码不能使用")}
                            end;
                        _Err ->
                            ?ERR("大世界请求邀请码信息时失败:~w", [_Err]),
                            {false, ?T("系统繁忙中，请稍后尝试")}
                    end
            end;
        _ ->
            {false, ?T("超出了回归码绑定时间")}
    end.

%% 判断server_id是否能连通
check_server_id({_, <<"symlf_", _/binary>>}, {_, <<"iosmlf_", _/binary>>}) -> false;
check_server_id({_, <<"iosmlf_", _/binary>>}, {_, <<"symlf_", _/binary>>}) -> false;
check_server_id(_, _) -> true.

%% @doc 同步绑定角色信息
-spec apply_bind_role(#invite_code_bind{}) -> ok | {false, binary()}.
apply_bind_role(BindRole = #invite_code_bind{bind_id = BindId, reg_idfa = RegIdfa, reg_ip = RegIp}) ->
    case catch ets:lookup(invite_code_role, BindId) of
        [#invite_code_role{return_num = Num, return_list = RList}] ->
            case Num >= ?invite_code_bind_num of
                true ->
                    {false, ?T("对方绑定角色已达上限")};
                false ->
                    case check_bind_role_source(RList, RegIdfa, RegIp) of
                        true ->
                            invite_code_mgr:cast({bind_return, BindRole}),
                            ok;
                        {false, Reason} ->
                            {false, Reason}
                    end
            end;
        _ ->
            {false, ?T("绑定失败")}
    end;
apply_bind_role(_) ->
    {false, ?T("与目标服务器互通失败")}.

check_bind_role_source(_, <<>>, _RegIp) ->
    true;
check_bind_role_source(_, <<"mac">>, _RegIp) ->
    true;
check_bind_role_source(_, <<"windows">>, _RegIp) ->
    true;
check_bind_role_source([], _RegIdfa, _RegIp) ->
    true;
check_bind_role_source([RoleId | T], RegIdfa, RegIp) ->
    case catch ets:lookup_element(invite_code_return_bind, RoleId, #invite_code_bind.reg_idfa) of
        RegIdfa ->
            {false, ?T("检查到异常，不能绑定该角色号")};
        _ ->
            case catch ets:lookup_element(invite_code_return_bind, RoleId, #invite_code_bind.reg_ip) of
                RegIp ->
                    {false, ?T("检查到异常，不能绑定该角色号")};
                _ ->
                    check_bind_role_source(T, RegIdfa, RegIp)
            end
    end.

%% @doc 绑定失败处理
-spec apply_bind_fail(#role{}, role_id()) -> ok.
apply_bind_fail(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{bind_roleid = BindId}}, BindId) ->
    notice:alert(?T("绑定失败，对方绑定人数达上限")),
    {ok, Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{bind_code = 0, bind_roleid = {0, <<>>}, bind_power = 0}}}.

%% @doc 推送角色奖励
-spec push_reward(#role{}) -> ok.
push_reward(#role{m_holiday_return = #m_holiday_return{reward_list = List}}) ->
    sys_conn:pack_send(19811, {List}),
    ok.

%% @doc 领取奖励
-spec get_reward(#role{}, Id::pos_integer()) -> {false, binary()} | {ok, #role{}, pos_integer(), pos_integer()}.
get_reward(Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{reward_list = RewardList}}, Id) ->
    case lists:keyfind(Id, 1, RewardList) of
        {Id, Num, Had} when Num > Had ->
            N = Num - Had,
            #{items := Items0} = invite_code_data:get_return(Id),
            Items = [{Bid,Val * N} || {Bid, Val} <- Items0],
            GL = format:val_to_gain(Items, invite_code),
            case role_gain:do_notice(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NewRewardList = lists:keyreplace(Id, 1, RewardList, {Id, Num, Had + N}),
                    NRole = Role1#role{m_holiday_return = MHolidayReturn#m_holiday_return{reward_list = NewRewardList}},
                    log:log_gain(GL, Role, NRole, ?LS("回归码奖励"), util:fbin("奖励id:~w,num:~w,had:~w", [Id, Num, Had])),
                    {ok, NRole, Num, Had + N}
            end;
        _ ->
            {false, ?T("没有奖励次数可领")}
    end.

%% @doc 计算奖励信息
calc_reward(Role) ->
    do_calc_reward(invite_code_data:list_return(), Role, false).
do_calc_reward([], Role, Flag) ->
    {Flag, Role};
do_calc_reward([Id | T], Role = #role{m_holiday_return = MHolidayReturn = #m_holiday_return{reward_list = RewardList}, misc = #role_misc{return_code_list = BindList}}, Flag) ->
    case calc_reward_finish_num(invite_code_data:get_return(Id), BindList) of
        0 ->
            do_calc_reward(T, Role, Flag);
        Num ->
            case lists:keyfind(Id, 1, RewardList) of
                false ->
                    do_calc_reward(T, Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{reward_list = [{Id, Num, 0} | RewardList]}}, true);
                {Id, N, Had} when Num > N ->
                    do_calc_reward(T, Role#role{m_holiday_return = MHolidayReturn#m_holiday_return{reward_list = lists:keyreplace(Id, 1, RewardList, {Id, Num, Had})}}, true);
                _ ->
                    do_calc_reward(T, Role, Flag)
            end
    end.
calc_reward_finish_num(#{conds := [{charge, NeedCharge}]}, BindList) ->
    length([1 || #invite_code_bind{return_charge = Charge} <- BindList, Charge >= NeedCharge]);
calc_reward_finish_num(#{conds := [{power, NeedPower}]}, BindList) ->
    length([1 || #invite_code_bind{return_power = Power} <- BindList, Power >= NeedPower]);
calc_reward_finish_num(_Data, _BindList) ->
    ?ERR("配置数据条件非法:~w", [_Data]),
    0.

%% @doc 获取绑定角色
-spec get_bind_role(#role{}, role_id()) -> false | {ok, #invite_code_bind{}}.
get_bind_role(#role{misc = #role_misc{return_code_list = RoleList}, m_holiday_return = #m_holiday_return{bind_roleid = BindRoleId}}, TarRoleId) ->
    case lists:keyfind(TarRoleId, #invite_code_bind.role_id, RoleList) of
        false when BindRoleId =:= TarRoleId -> %% 自己绑定的
            case ets:lookup(invite_code_return_bind, TarRoleId) of
                [R] -> {ok, R};
                _ -> false
            end;
        false -> false;
        R -> {ok, R}
    end.


