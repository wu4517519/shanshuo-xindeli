%%----------------------------------------------------
% 角色操作监控
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_monitor).
-export([check/6, check_role/1]).
-include("common.hrl").
-include("role.hrl").
-include("assets.hrl").
-include("var.hrl").
-include("partner.hrl").

%% @doc 角色操作检查
-spec check(Mod::atom(), Code::pos_integer(), Data::tuple(), Line::pos_integer(), NewRole::#role{}, OldRole::#role{}) -> #role{}.
check(Mod, Code, Data, Line, Role, OldRole) ->
    case catch check_role(Role) of 
        true ->
            Role1 = case erase(evt_transaction) of
                        Evts = [_ | _] -> %% 有事件需要处理
                            case catch role_trigger:fire(lists:reverse(Evts), Role) of
                                Role0 when is_record(Role0, role) -> Role0;
                                _ -> Role
                            end;
                        _ ->
                            Role
                    end,
            Role3 = case erase(partner_attr_update) of
                        ?true ->
                            catch endless_employ:sync(Role1),
                            case catch role_misc:calc_power(Role1) of
                                {ok, Role2} -> Role2;
                                _ -> Role1
                            end;
                        _ -> Role1
                    end,
            case catch do_check(Mod, Code, Data, Line, Role3, OldRole) of
                NRole when is_record(NRole, role) -> NRole;
                _Err ->
                    ?ERR("角色[~ts]监控出错:~w", [Role#role.name, _Err]),
                    Role3
            end;
        _Err ->
            ?ERR("角色[~ts]数据出现严重异常:~w, ~w", [OldRole#role.name, {Mod, Code}, _Err]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("异常操作"), ?LS("角色操作异常，需马上上线查看处理")),
            sys_conn:pack_send(10310, {1, ?T("异常操作,请联系GM!!!")}),
            util:sleep(500),
            catch erlang:exit(get('@conn_pid'), kill), %% 强制关闭之前的连接器
            OldRole 
    end.
do_check(Mod, Code, Data, Line, Role = #role{is_gain = ?true}, OldRole) ->
    catch log_file:log(Mod, Code, Data, Line, Role),
    case is_integer(Code) andalso Code > 10000 andalso get(rpc_role_gain) =:= undefined of 
        true -> put(rpc_role_gain, Code);
        _ -> skip 
    end,
    erase(role_loss_items),
    erase(role_gain_items),
    erase(role_gain_log_items),
    catch guild_member:update_donate(Mod, Code, Role, OldRole),
    catch role_gain:auto_sell_eqm(Role),
    CheckRole = Role#role{is_gain = ?false, need_sync = ?true},
    LevRole = 
    case catch role_listener:lev_up(OldRole, CheckRole) of
        NR when is_record(NR, role) -> NR;
        _Err ->
            ?ERR("角色[~ts]升级处理出错:~w", [Role#role.name, _Err]),
            CheckRole
    end,
    case catch role_listener:vip_lev_up(OldRole, LevRole) of 
        VipRole when is_record(VipRole, role) -> VipRole;
        _Err1 -> 
            ?ERR("角色[~ts]VIP升级处理出错:~w", [Role#role.name, _Err1]),
            LevRole 
    end;
do_check(_Mod, _Code, _Data, _Line, Role, _OldRole) ->
    Role.

%% 检查角色重要数据正常性
check_role(Role = #role{type = role}) ->
    do_check_role_fields([assets, m_var, partner_bag], Role);
check_role(_) ->
    role_data_error.

do_check_role_fields([], _Role) ->
    true;
do_check_role_fields([assets | _], #role{assets = Assets = #assets{ver = -1}}) ->
    {assets_data_error, Assets};
do_check_role_fields([m_var | _], #role{m_var = MVar = #m_var{ver = -1}}) ->
    {var_data_error, MVar};
do_check_role_fields([partner_bag | _], #role{partner_bag = Data = #partner_bag{ver = -1}}) ->
    {partner_data_error, Data};
do_check_role_fields([_ | T], Role) ->
    do_check_role_fields(T, Role).
