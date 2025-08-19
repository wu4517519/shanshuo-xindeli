%%----------------------------------------------------
% 资产转换处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-define(CONVERT_VER, 1).    %% 版本信息

%% 个人资产转换信息
-record(m_convert, {
    ver = ?CONVERT_VER
    ,coin_ref_time = 0      %% 刷新时间
    ,coin_list = []         %% 兑换信息
}).
