%%%-------------------------------------------------------------------
%% 杂项处理
%%% @author whjing2012
%%%-------------------------------------------------------------------
-module(misc_rpc).
-export([handle/3, send_10997/1, send_10996/1, send_10995/1]).
-include("common.hrl").
-include("role.hrl").
-include("activity.hrl").
-include("pos.hrl").
-include("var.hrl").
-include("role_misc.hrl").
-include("voting.hrl").

%% GM封号
handle(10900, {Rid, SrvId, _Hour, _Msg}, #role{id = {Rid, SrvId}}) ->
    {reply, {?false, ?T("别对自己进行该操作")}};
handle(10900, {_Rid, _SrvId, _Hour, _Msg}, _Role) ->
    {reply, {?false, ?T("不是GM，非法操作")}};

%% GM禁言
handle(10901, {Rid, SrvId, _Hour, _Msg}, #role{id = {Rid, SrvId}}) ->
    {reply, {?false, ?T("别对自己进行该操作")}};
handle(10901, {_Rid, _SrvId, _Hour, _Msg}, _Role) ->
    {reply, {?false, ?T("不是GM，非法操作")}};

%% GM踢人
handle(10902, {Rid, SrvId, _Msg}, #role{id = {Rid, SrvId}}) ->
    {reply, {?false, ?T("别对自己进行该操作")}};
handle(10902, {_Rid, _SrvId, _Msg}, _Role) ->
    {reply, {?false, ?T("不是GM，非法操作")}};

%% 世界等级信息
handle(10905, {}, _Role) ->
    {reply, {world_lev:get_world_lev()}};

%% 开服天数
handle(10906, {}, _Role) ->
    {reply, {date:open_srv_day()}};

%% 功能屏蔽处理
handle(10907, {}, _Role) ->
    {reply, {util:int_bool(sys_env:get(sys_ban_rename, false))}};

%% 全服活动的活动状态
handle(10922, {}, Role) ->
    activity_global:send_all_activity(Role),
    {ok};

%% 全服活动的单个活动状态
handle(10923, {Id}, _Role) ->
    case activity_global:get_activity(Id) of
        undefined -> {reply,{ Id, 0, []}};
        AC -> {reply,{Id, AC#activity.status, activity_global:activity_data(AC, date:unixtime() )}}
    end;


%% 个人活动图标的活动状态
handle(10924, {}, Role) ->
    activity_self:send_all_activity(Role),
    {ok};

%% 个人活动图标的单个活动状态
handle(10925, {Id}, _Role) ->
    case activity_self:get_activity(Id) of
        {error, undefined} -> {reply, {Id, 0, [], []}};
        {ok, AC} ->
            {reply,{Id, AC#activity.status, activity_self:activity_data(AC, date:unixtime() ), []}}
    end;

%% 时间福利信息
handle(10926, {}, Role) ->
    misc:push_time_reward(Role),
    ok;

%% 领取时间福利
handle(10927, {Id}, Role) ->
    case misc:get_time_reward(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, 0}};
        {ok, NRole, Time} ->
            {reply, {?true, <<>>, Time}, NRole}
    end;

%% 判断是否白名单
handle(10928, {}, _Role = #role{account = Account}) ->
    case ip_mgr:is_white_acc(Account) of
        true ->
            sys_conn:pack_send(10928, {1});
        _ ->
            sys_conn:pack_send(10928, {0})
    end,
    ok;

%% 点击分享游戏
handle(10929, {}, Role) ->
    {ok, Role1} = holiday_lucky_dog_lib:fire(Role, evt_share_game, 0),
    {reply, {?true, <<>>}, Role1};

%% 获取开服时间
handle(10930, {}, _Role) ->
    OpenTimeStamp = game_lib:server_open_time(ms),
    {reply, {?true, OpenTimeStamp}};

%% 二维码状态
handle(10931, {}, #role{account = Account}) ->
    {reply, {qrcode_data:acc(Account)}};

%% @doc 领取媒体卡
handle(10945, {Id}, Role) ->
    case media_card:exchange(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, ?T("领取成功")}, NRole}
    end;

%% @doc 微信活动是否已完成
handle(10946, {}, Role) ->
    media_card:is_finish(Role),
    ok;

%% 第三方充值处理
handle(10947, {PackageId, NotifyUrl}, Role) ->
    {reply, misc:get_pay_url(Role, PackageId, NotifyUrl)};

%% 获取所有通知
handle(10950, {}, Role) ->
    notice_board:push(Role, all),
    ok;

%% 读取通知
handle(10952, {Id}, Role) ->
    NRole = notice_board:read(Role, Id),
    {reply, {?true, <<>>, Id}, NRole};

%% 读取通知
handle(10956, {Type, Id}, Role) ->
    L = var:get_var(Role, acc, ?var_other_five_guidance, []),
    NRole = var:set_var(Role, acc, ?var_other_five_guidance, lists:delete({Type, Id}, L)),
    {ok, NRole};

%% 进入战斗信息
handle(10958, {Combat_Msg}, #role{name = Name, ui_combat_type = UiCombatType, combat_pid = CombatPid, combat_type_list = CombatTypeList}) ->
    ?INFO("当前UI战斗类型:~w,角色名：~ts,战斗进程pid:~w,战斗类型:~w,战斗信息：~ts",[UiCombatType,Name,CombatPid,CombatTypeList,Combat_Msg]),
    {ok};

%% @doc 实名认证奖励是否领取
handle(10960, {}, Role) ->
    role_auth_award:info(Role),
    ok;

%% @doc 领取实名认证奖励
handle(10961, {}, Role) ->
    case role_misc:check_cd(rpc_10961, 3000) of
        false ->
            {reply, {?false, ?T("操作过于频繁")}};
        _ ->
            case role_auth_award:get_award(Role) of
                {false, Reason} ->
                    {reply, {?false, Reason}};
                {false, Msg, NewRole} ->
                    {reply, {?false, Msg}, NewRole};
                {ok, NRole} ->
                    {reply, {?true, ?T("领取成功")}, NRole}
            end
    end;

%% @doc 获取token
handle(10971, {HolidayBid}, Role) ->
    case misc:get_holiday_token(Role, HolidayBid) of
        {false, Reason} ->
            {reply, {?false, Reason, <<>>}};
        {ok, NRole, Token} ->
            {reply, {?true, <<>>, Token}, NRole}
    end;

%% 红点系列已点过的红点
handle(10985, {}, Role) ->
    red_point:push(Role, 10985),
    ok;

%% 消除红点
handle(10986, {Id}, Role) ->
    NewRole = red_point:point(Role, Id),
    {ok, NewRole};

%% 订阅特权红点状态
handle(10987, {}, Role) ->
    subscriber:push(Role, 10987),
    ok;

%% 订阅特权取消红点
handle(10988, {}, Role) ->
    NewRole = subscriber:delete_point(Role),
    {ok, NewRole};

%% 订阅特权状态
handle(10989, {}, Role) ->
    subscriber:push(Role, 10989),
     ok;

%% 验证码验证请求
handle(10990, {Code, Cmd}, Role = #role{misc = RoleMisc}) ->
    case captcha:auth(Cmd, Code) of
        ok when Code =:= 0 -> %% 刷新请求过频繁 不处理
            ok;
        ok ->
            {reply, {1, Cmd, <<>>}};
        false -> 
            {reply, {99, Cmd, <<>>}};
        {ok, {monitor, _Data}} -> %% 验证通过 由RPC回调处理
            notice:alert(?T("验证成功")),
            {reply, {1, Cmd, <<>>}, Role#role{misc = RoleMisc#role_misc{need_captcha = 0}}};
        {ok, {rpc, Data}} -> %% 验证通过 由RPC回调处理
            role:redirect(self(), Cmd, Data),
            put({captcha_auth, Cmd, Data}, true),
            {reply, {1, Cmd, <<>>}};
        {ok, {cb_fun, FunInfo}} -> %% 验证通过 由注册方法回调处理
            sys_conn:pack_send(10990, {1, Cmd, <<>>}),
            Rtn = case FunInfo of
                {undefined, F, A} -> erlang:apply(F, [Role | A]);
                {M, F, A} -> erlang:apply(M, F, [Role | A])
            end,
            case Rtn of
                ok -> ok;
                {ok, NewRole} -> {ok, NewRole};
                Err ->
                    ?ERR("[~s]处理验证码回调时发生异常，无效的返回值: ~w", [Role#role.name, Err]),
                    ok
            end;
        {refresh, ImgType, ImgBin} -> %% 刷新验证码
            {reply, {ImgType, Cmd, ImgBin}};
        {false, ImgType, ImgBin} -> %% 输入错误 刷新验证码后要求重新输入
            notice:alert(?T("验证码错误")),
            {reply, {ImgType, Cmd, ImgBin}}
    end;

%%合服投票状态
handle(10991, {}, Role) ->
    case voting_mgr:push_status(Role) of
        {ok, Status, IsVote, Flag, LastTime} ->
            {reply, {Status, IsVote, Flag, LastTime}};
        _ ->
            {reply, {?VOTING_NO, ?false, ?false, 0}}
    end;

%%合服投票结果
handle(10992, {}, _Role) ->
    case voting_mgr:push_result() of
        {ok, AgreePoints, DisagreePoints, Id} ->
            {reply, {?true, <<>>, AgreePoints, DisagreePoints, Id}};
        {false, Reason} ->
            {reply, {?false, Reason, 0, 0, 0}}
    end;

%%合服投票
handle(10993, {Flag}, Role) ->
    case voting_mgr:vote(Role, Flag) of
        ok ->
            {reply, {?true, ?T("投票成功")}};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("投票失败")}}
    end;

%% 发送合服服务器ID列表
handle(10995, {}, Role) ->
    send_10995(Role),
    {ok};

%% 服务器版本标签
handle(10997, {}, _Role) ->
    send_10997(_Role),
    {ok};

%% 客户端错误信息
handle(10999, {Msg}, Role) ->
    log:save(log_cli_error, {Role, Msg}),
    ?INFO("[~ts]客户端错误提示信息 lua_error:~ts",[Role#role.name, Msg]),
    {ok};

%% 通用提示回复
handle(16800, {Idx, Val, Str}, Role) ->
    case notice_below:reply(Role, Idx, Val, Str) of
        {ok, NRole} ->
            {ok, NRole};
        _ ->
            ok
    end;

%% 请求战斗外buff列表
handle(16801, _, Role) ->
    role_buff:push(Role),
    ok;

handle(_Cmd, _Data, _Role) ->
    {error, unknown_cmd}.


%% 服务器版本标签
%% 0:正常服,1:封测服(会开封测活动,屏蔽充值)
send_10997(_Role) ->
    Flag =
    case game_lib:is_test() of
        true -> 1;
        _ -> 0
    end,
    role:pack_send(10997, {Flag}),
    ok.

send_10996(_Role) ->
    Data = cli_ver_data_new:get_data(),
    role:pack_send(10996, {Data}),
    ok.

%% 发送合服服务器ID列表
send_10995(_Role) ->
    MainSrvId = sys_env:get(server_id),
    Full = sys_lib:srv_full_id(),
    role:pack_send(10995, {MainSrvId, Full}),
    ok.
