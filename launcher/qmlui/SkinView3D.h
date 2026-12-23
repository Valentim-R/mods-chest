// SPDX-License-Identifier: GPL-3.0-only
#pragma once
#include <QQuickPaintedItem>

class SkinView3D : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QString skinPath MEMBER m_skinPath NOTIFY textureChanged)
    Q_PROPERTY(QString capePath MEMBER m_capePath NOTIFY textureChanged)
    Q_PROPERTY(QString modelName MEMBER m_model NOTIFY poseChanged)
    Q_PROPERTY(double yaw MEMBER m_yaw NOTIFY poseChanged)
    Q_PROPERTY(double pitch MEMBER m_pitch NOTIFY poseChanged)
    Q_PROPERTY(bool bust MEMBER m_bust NOTIFY poseChanged)
    Q_PROPERTY(bool faceOnly MEMBER m_faceOnly NOTIFY poseChanged)
    Q_PROPERTY(int revision MEMBER m_revision NOTIFY textureChanged)
   public:
    SkinView3D();
    void paint(QPainter* painter) override;
   signals:
    void textureChanged();
    void poseChanged();

   private:
    QString m_skinPath, m_capePath, m_model;
    QImage m_source, m_skin, m_cape;
    QString m_renderedModel;
    double m_yaw = 0, m_pitch = .12;
    bool m_bust = false;
    bool m_faceOnly = false;
    int m_revision = 0;
};
