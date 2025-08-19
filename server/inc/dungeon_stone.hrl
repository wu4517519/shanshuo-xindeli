%%----------------------------------------------------
% 宝石副本
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(M_DUN_STONE_VER, 3).   %% 版本

%% 角色数据
-record(m_dun_stone, {
    ver = ?M_DUN_STONE_VER
    ,had_num = 0        %% 已用次数（废弃）
    ,can_num = 0        %% 可用次数（废弃）
    ,buy_num = 0        %% 购买次数（废弃）
    ,pass_id = 0        %% 已通关id（废弃）
    ,list = []          %% 副本挑战列表信息
    ,pass_dun = []      %% 已通关副本
}).
