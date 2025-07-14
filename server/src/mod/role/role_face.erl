%%----------------------------------------------------
%% @doc  头像处理
%% @author whing2012
%% @end
%%----------------------------------------------------
-module(role_face).
-export([
    init/0
    ,login/1
    ,set_face/2
    ,get_face/1
    ,def_face/1
    ,add_face/2
    ,del_face/2
    ,face_info/1
    ,upload_start/1
    ,upload_finish/1
    ,upload_use/1
    ,upload_clear/1
]).
-include("common.hrl").
-include("role.hrl").
-include("vip.hrl").
-include("partner.hrl").
-include("face.hrl").
-include("var.hrl").

%% @doc 初始化
-spec init() -> #m_face{}.
init() -> #m_face{}.

%% @doc 角色登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{id = RoleId}) ->
    case catch ets:member(role_face_verify, RoleId) of 
        true ->
            role_lib:cast(by_id, RoleId, {?MODULE, upload_clear, []});
        _ -> skip 
    end,
    {ok, Role}.

%% @doc 默认头像
-spec def_face(#role{}) -> pos_integer().
def_face(#role{platform = <<"verifyios">>}) -> util:rand_list(partner_data:list());
def_face(#role{sex = ?sex_female}) -> ?partner_init_id_woman;
def_face(_) -> ?partner_init_id_male.

%% @spec set_face(Role, FaceId) -> {ok, NewRole}|{error, Msg}
%% FaceId = int() 客户端传来所要设置的头像
%% @doc 设置头像功能 需要判断是否在已有或基础头像内
set_face(Role = #role{face_id = FaceId, m_face = #m_face{status = ?FACE_STATUS_NO}}, FaceId) ->
    {ok, Role};
set_face(Role = #role{m_face = MFace}, FaceId) ->
    case lists:member(FaceId, get_face(Role)) of
        true ->
            NRole = Role#role{face_id = FaceId, m_face = MFace#m_face{status = ?FACE_STATUS_NO}},
            sync_info(NRole),
            {ok, NRole};
        false ->
            {error, ?T("头像设置失败")}
    end.

add_face(Role = #role{face_list = FaceList}, FaceId) ->
    Role#role{face_list = [FaceId | lists:delete(FaceId, FaceList)]}.

del_face(Role = #role{face_id = UseId, face_list = FaceList}, FaceId) when is_integer(FaceId) ->
    NRole = Role#role{face_list = lists:delete(FaceId, FaceList)},
    case UseId == FaceId of
        true ->
            InitId = def_face(NRole),
            case set_face(NRole, InitId) of
                {ok, NewRole} ->
                    sys_conn:pack_send(10327, {?true, ?T("皮肤已过期，重新获得后可继续使用该头像"), InitId}),
                    NewRole;
                _ -> NRole
            end;
        _ ->
            NRole
    end;
del_face(Role, _FaceId) ->
    Role.

%% @spec get_face(Role) -> lists()
%% @doc 获取全部可设置头像
get_face(Role = #role{face_list = FaceList, partner_bag = #partner_bag{partner_had = PartnerIds}}) ->
    [def_face(Role) | FaceList] ++ [IdT|| {IdT, _, _, _} <- PartnerIds].

%% @doc 获取头像信息
-spec face_info(#role{} | #role_robot{}) -> tuple().
face_info(#role{face_id = FaceId, m_face = #m_face{status = ?FACE_STATUS_FINISH, file = FaceFile, update_time = UpdateTime}}) ->
    {FaceId, FaceFile, UpdateTime};
face_info(#role{face_id = FaceId}) ->
    {FaceId, <<>>, 0};
face_info(#role_robot{face_id = FaceId, face_file = FaceFile, face_update_time = UpdateTime}) ->
    {FaceId, FaceFile, UpdateTime}.

%% @doc 通知上传开始
-spec upload_start(#role{}) -> {ok, tuple(), #role{}}.
upload_start(Role = #role{m_face = _MFace}) ->
    FaceFile = file_name(Role),
    Data = {?FACE_UPLOAD_SECRETID, ?FACE_UPLOAD_SECRETKEY, FaceFile},
    {ok, Data, Role}.

file_name(#role{id = {Rid, SrvId}}) ->
    util:fbin("face_~w_~s", [Rid, SrvId]).

%% @doc 通知上传成功
-spec upload_finish(#role{}) -> {ok, tuple(), #role{}} | {false, binary()}.
upload_finish(Role = #role{m_face = MFace, lev = Lev}) when Lev >= 50 ->
    case var:get_var(Role, other, ?var_other_face_upload_cd_time, 0) > date:unixtime() of 
        true ->
            {false, ?T("因您上传过违规图片，所以暂时无法使用自定义头像！")};
        _ ->
            case sys_env:get(sys_ban_rename, false) of
                true ->
                    {false, ?T("功能维护中，暂时关闭，请谅解")};
                _ ->
                    Now = date:unixtime(),
                    FaceFile = file_name(Role),
                    NRole = Role#role{m_face = MFace#m_face{status = ?FACE_STATUS_FINISH, update_time = Now, file = FaceFile}},
                    sync_info(NRole),
                    log(NRole),
                    {ok, {FaceFile, Now}, NRole} 
            end
    end;
upload_finish(_Role) ->
    {false, ?T("等级不足")}.

%% @doc 通知上传成功
-spec upload_use(#role{}) -> {ok, tuple(), #role{}} | {false, binary()}.
upload_use(Role = #role{m_face = MFace = #m_face{file = FaceFile, update_time = Time}}) when FaceFile =/= <<>> andalso Time > 0 ->
    NRole = Role#role{m_face = MFace#m_face{status = ?FACE_STATUS_FINISH}},
    sync_info(NRole),
    log(NRole),
    {ok, {FaceFile, Time}, NRole};
upload_use(_Role) ->
    {false, ?T("没有上传过头像")}.

%% @doc 清除上传头像信息
-spec upload_clear(#role{}) -> {ok, #role{}}.
upload_clear(Role = #role{id = RoleId, face_id = FaceId, m_face = MFace = #m_face{file = FaceFile}}) when FaceFile =/= <<>> ->
    Role1 = Role#role{m_face = MFace#m_face{status = ?FACE_STATUS_NO, update_time = 0, file = <<>>}},
    NRole = var:set_var(Role1, other, ?var_other_face_upload_cd_time, date:unixtime() + ?day_s(7)),
    sync_info(NRole),
    d_ets_lib:clear_d_ets(role_face_verify, RoleId),
    sys_conn:pack_send(10327, {?true, <<>>, FaceId}),
    {ok, NewRole} = mail:add(NRole, {?T("头像违规处理"), ?T("亲爱的冒险者，系统检测到您上传的头像在游戏内存在传播不当信息行为，影响游戏内环境，已对您的自定义头像撤销处理，且7天内无法更换自定义头像，感谢您的配合。 感谢你对游戏的支持，祝你生活愉快！"), [], [], ?T("头像违规处理"), ?day_s(7) + date:unixtime()}),
    {ok, NewRole};
upload_clear(Role = #role{id = RoleId}) ->
    d_ets_lib:clear_d_ets(role_face_verify, RoleId),
    {ok, Role}.

sync_info(Role = #role{id = RoleId}) ->
    role_query:sync_cache(Role),
    friend:save_info(Role),
    invite_code:sync_info(Role),
    guild_member:update(Role, sync),
    arena_mgr:sync_role(Role, all),
    sky_ladder_mgr:sync_role(Role, all),
    role_robot:sync_role(Role),
    primus:sync_role(Role),
    {FaceId, FaceFile, FaceUpdateTime} = face_info(Role),

    {ok, RandVisit} = role_convert:do(home_rand_visit, Role),
    home_mgr:sync_rand_visit(RandVisit),
    arena_team_member:update_member(Role, set_face),

    rank_listener:update_val(face, RoleId, {FaceId, FaceUpdateTime, FaceFile}).

%% @doc 头像日志上报
log(#role{platform = Platform, zone_id = ZoneId, channel = Channel, id = {Rid, _}, account = Account, m_face = #m_face{file = File, update_time = Time}, name = RName}) ->
    Image = util:fbin("http://sszg-image-1256453865.picsh.myqcloud.com/sszg_head/~s.jpg", [File]),
    log_http:send("message/headReview", [{platform_name, Platform}, {channel_name, Channel}, {gameserver_no, ZoneId}, {role_id, Rid}, {role_name, RName}, {account, Account}, {image, Image}, {num, 1}, {post_time, Time}]),
    ok.
